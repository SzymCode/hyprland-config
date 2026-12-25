#!/usr/bin/env python3
"""Grind panel: project, workspace, RAM% and CPU% for the current grind session."""

from __future__ import annotations

import fcntl
import json
import os
import re
import socket
import subprocess
import sys
import time
from pathlib import Path

Gdk = None
GLib = None
Gtk = None


def load_gtk() -> None:
    global Gdk, GLib, Gtk
    if Gtk is not None:
        return
    import gi

    gi.require_version("Gtk", "4.0")
    gi.require_version("Gdk", "4.0")
    from gi.repository import Gdk as GdkModule
    from gi.repository import GLib as GLibModule
    from gi.repository import Gtk as GtkModule

    Gdk = GdkModule
    GLib = GLibModule
    Gtk = GtkModule

HOME = Path.home()
CACHE_DIR = HOME / ".cache/hyprland-config"
MAP_FILE = CACHE_DIR / "grind-map.txt"
WINDOWS_FILE = CACHE_DIR / "grind-windows"
SOCK_FILE = CACHE_DIR / "grind-panel.sock"
LOCK_FILE = CACHE_DIR / "grind-panel.lock"
APP_ID = "com.szymcode.grind-panel"
PAGE_KB = os.sysconf("SC_PAGE_SIZE") // 1024

IDE_LOGS = {
    "cursor": HOME / ".config/Cursor/logs",
    "antigravity-ide": HOME / ".config/Antigravity IDE/logs",
}
IDENTITY_CACHE: dict[str, tuple[float, str]] = {}

CSS = b"""
window {
  background: rgba(18, 18, 22, 0.94);
  color: #f2f2f2;
}
.panel {
  padding: 16px 18px 14px 18px;
}
.title {
  font-size: 16px;
  font-weight: 700;
  margin-bottom: 10px;
}
.hint {
  color: #b8b8c2;
  font-size: 12px;
  margin-top: 10px;
}
.table,
.table:focus,
.table:focus-visible,
.table:focus-within,
scrolledwindow,
scrolledwindow:focus,
scrolledwindow:focus-visible,
scrolledwindow:focus-within,
treeview,
treeview:focus,
treeview:focus-visible,
treeview.view,
treeview.view:focus,
treeview.view:focus-visible {
  background: transparent;
  outline: none;
  outline-width: 0;
  outline-style: none;
  box-shadow: none;
  border: none;
}
.table header,
.table header button,
.table header button:hover,
.table header button:active {
  background: transparent;
  background-image: none;
  border: none;
  box-shadow: none;
}
.table header label {
  color: #d7d7de;
  font-weight: 700;
  padding: 6px 10px;
}
.table row label {
  padding: 7px 10px;
}
.table:selected,
.table row:selected,
.table row:selected label,
treeview.view:selected {
  background: rgba(120, 170, 255, 0.28);
  color: #ffffff;
}
"""


def read_lines(path: Path) -> list[str]:
    if not path.is_file():
        return []
    return [line.strip() for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]


def hypr_clients() -> list[dict]:
    raw = subprocess.check_output(["hyprctl", "clients", "-j"], text=True)
    return json.loads(raw)


def mem_total_kb() -> int:
    for line in Path("/proc/meminfo").read_text().splitlines():
        if line.startswith("MemTotal:"):
            return int(line.split()[1])
    return 1


def total_cpu_ticks() -> int:
    vals = [int(x) for x in Path("/proc/stat").read_text().splitlines()[0].split()[1:]]
    return sum(vals)


def snapshot_processes() -> dict[int, dict]:
    procs = {}
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        try:
            raw = (entry / "stat").read_text()
            after = raw[raw.rfind(")") + 2 :].split()
            cmd = (entry / "cmdline").read_bytes().replace(b"\x00", b" ").decode("utf-8", "replace")
            procs[pid] = {
                "ppid": int(after[1]),
                "ticks": int(after[11]) + int(after[12]),
                "rss": int(after[21]) * PAGE_KB,
                "start": int(after[19]),
                "cmd": cmd,
            }
        except (OSError, IndexError, ValueError):
            continue
    return procs


def children_map(procs: dict[int, dict]) -> dict[int, list[int]]:
    kids: dict[int, list[int]] = {}
    for pid, info in procs.items():
        kids.setdefault(info["ppid"], []).append(pid)
    return kids


def descendants(pid: int, kids: dict[int, list[int]]) -> list[int]:
    found = []
    stack = [pid]
    seen = set()
    while stack:
        current = stack.pop()
        if current in seen:
            continue
        seen.add(current)
        found.append(current)
        stack.extend(kids.get(current, []))
    return found


def fd_targets(pid: int) -> list[str]:
    targets = []
    try:
        entries = list(Path(f"/proc/{pid}/fd").iterdir())
    except OSError:
        return targets
    for entry in entries:
        try:
            targets.append(os.readlink(entry))
        except OSError:
            continue
    return targets


def latest_log_dir(root: Path) -> Path | None:
    if not root.is_dir():
        return None
    dirs = [p for p in root.iterdir() if p.is_dir()]
    if not dirs:
        return None
    return max(dirs, key=lambda p: p.stat().st_mtime)


def window_identity(log_dir: Path) -> str:
    stamp = 0.0
    if log_dir.is_dir():
        try:
            stamp = max((path.stat().st_mtime for path in log_dir.rglob("*.log")), default=0.0)
        except OSError:
            stamp = 0.0
    cached = IDENTITY_CACHE.get(str(log_dir))
    if cached and cached[0] == stamp:
        return cached[1]

    chunks = []
    if log_dir.is_dir():
        for path in log_dir.rglob("*.log"):
            try:
                if path.stat().st_size > 1_000_000:
                    continue
                chunks.append(path.read_text(encoding="utf-8", errors="replace"))
            except OSError:
                continue
    text = "\n".join(chunks)
    items = re.findall(r"file:///home/[^/\s]+/projects/[A-Za-z0-9_./%-]+", text)
    items += re.findall(r"/home/[^/\s]+/projects/[A-Za-z0-9_./-]+", text)
    remote = re.findall(r"vscode-remote://[^\s\"']+", text)

    roots = []
    for item in items:
        path = item.replace("file://", "")
        parts = Path(path).parts
        if "projects" not in parts:
            continue
        idx = parts.index("projects")
        root = str(Path(*parts[: min(len(parts), idx + 3)]))
        if root not in roots:
            roots.append(root)
    if remote:
        roots.append(remote[-1])
    identity = " ".join(roots)
    IDENTITY_CACHE[str(log_dir)] = (stamp, identity)
    return identity


def renderer_pids(class_name: str, clients: list[dict], procs: dict[int, dict], kids: dict[int, list[int]]) -> list[int]:
    mains = [c.get("pid") for c in clients if (c.get("class") or "").lower() == class_name and c.get("pid")]
    if not mains:
        return []
    found = []
    for pid in descendants(int(mains[0]), kids):
        info = procs.get(pid)
        if not info:
            continue
        cmd = info["cmd"]
        if "--type=zygote" not in cmd or "--no-zygote-sandbox" in cmd:
            continue
        if info["rss"] < 120_000:
            continue
        found.append(pid)
    found.sort(key=lambda pid: procs[pid]["rss"], reverse=True)
    return found


def live_ide_windows(class_name: str, clients: list[dict], procs: dict[int, dict], kids: dict[int, list[int]]) -> list[dict]:
    log_root = latest_log_dir(IDE_LOGS[class_name])
    if not log_root:
        return []

    best_hosts: dict[str, int] = {}
    host_pattern = re.compile(rf"{re.escape(str(log_root))}/(window\d+)/exthost/exthost\.log$")
    main_pids = [c.get("pid") for c in clients if (c.get("class") or "").lower() == class_name and c.get("pid")]
    candidates = descendants(int(main_pids[0]), kids) if main_pids else []
    for pid in candidates:
        info = procs.get(pid)
        if not info or "node.mojom.NodeService" not in info["cmd"]:
            continue
        window_name = None
        for target in fd_targets(pid):
            match = host_pattern.search(target)
            if match:
                window_name = match.group(1)
                break
        if not window_name:
            continue
        current = best_hosts.get(window_name)
        if current is None or info["rss"] > procs[current]["rss"]:
            best_hosts[window_name] = pid

    windows = []
    for window_name, pid in best_hosts.items():
        windows.append(
            {
                "class": class_name,
                "log_window": window_name,
                "exthost": pid,
                "identity": window_identity(log_root / window_name),
            }
        )

    windows.sort(key=lambda item: int(item["log_window"].replace("window", "")))
    renderers = renderer_pids(class_name, clients, procs, kids)[: len(windows)]
    renderers.sort(key=lambda pid: procs[pid]["start"])
    for index, window in enumerate(windows):
        window["renderer"] = renderers[index] if index < len(renderers) else None
    return windows


def project_tokens(value: str) -> set[str]:
    text = (value or "").lower()
    tokens = set()
    if text:
        tokens.add(Path(text).name.lower() if "/" in text else text)
    for part in re.split(r"[^a-z0-9._+-]+", text):
        if len(part) >= 4:
            tokens.add(part)
    return tokens


def match_score(project: str, ide_window: dict, client: dict | None) -> int:
    identity = (ide_window.get("identity") or "").lower()
    title = ((client or {}).get("title") or "").lower()
    project_l = (project or "").lower()
    name = Path(project_l).name if project_l.startswith("/") else project_l
    score = 0
    if project_l and project_l in identity:
        score += 10
    if name and name in identity:
        score += 8
    if name and name in title:
        score += 6
    for token in re.findall(r"[a-z0-9._-]{5,}", title):
        if token in identity:
            score += 4
    score += len(project_tokens(project) & project_tokens(identity))
    score += len(project_tokens(title) & project_tokens(identity))
    if "ssh" in title and "remote" in identity:
        score += 5
    return score


def ide_icon_name(class_name: str) -> str:
    if class_name == "antigravity-ide":
        return "antigravity-ide"
    if class_name == "cursor":
        return "co.anysphere.cursor"
    return "application-x-executable"


def short_name(project: str) -> str:
    if not project:
        return "unknown"
    if project.startswith("/"):
        return Path(project).name
    return project


def display_name(project: str, client: dict | None) -> str:
    title = ((client or {}).get("title") or "").strip()
    class_name = ((client or {}).get("class") or "").lower()
    if class_name == "antigravity-ide" and " - Antigravity" in title:
        return title.split(" - Antigravity", 1)[0].strip()
    parts = [part.strip() for part in title.split(" - ") if part.strip()]
    if len(parts) >= 2:
        return parts[-2]
    return short_name(project)


def window_pids(ide_window: dict, procs: dict[int, dict], kids: dict[int, list[int]]) -> list[int]:
    pids = []
    if ide_window.get("renderer"):
        pids.append(ide_window["renderer"])
    host = ide_window["exthost"]
    pids.extend(descendants(host, kids))
    needle = f"--clientProcessId={host}"
    for pid, info in procs.items():
        if needle in info["cmd"]:
            pids.extend(descendants(pid, kids))
    return list(dict.fromkeys(pids))


def collect_rows(prev: dict | None = None) -> tuple[list[dict], dict]:
    mapping = read_lines(MAP_FILE)
    addresses = read_lines(WINDOWS_FILE)
    clients_list = hypr_clients()
    clients = {c.get("address"): c for c in clients_list}
    procs = snapshot_processes()
    kids = children_map(procs)

    ide_windows = []
    for class_name in IDE_LOGS:
        ide_windows.extend(live_ide_windows(class_name, clients_list, procs, kids))

    used = set()
    rows = []
    now_ticks = total_cpu_ticks()
    snapshot = {"ticks": now_ticks, "procs": {pid: info["ticks"] for pid, info in procs.items()}}
    mem_kb = mem_total_kb()

    for index, line in enumerate(mapping):
        parts = line.split(None, 1)
        workspace = parts[0] if parts else "?"
        project = parts[1] if len(parts) > 1 else line
        address = addresses[index] if index < len(addresses) else None
        client = clients.get(address) if address else None
        class_name = ((client or {}).get("class") or "").lower()

        best = None
        best_score = 0
        for ide_window in ide_windows:
            key = (ide_window["class"], ide_window["log_window"])
            if key in used:
                continue
            if class_name and ide_window["class"] != class_name:
                continue
            score = match_score(project, ide_window, client)
            if score > best_score:
                best = ide_window
                best_score = score
        if best and best_score > 0:
            used.add((best["class"], best["log_window"]))

        pids = window_pids(best, procs, kids) if best else []
        rss_kb = 0
        for pid in pids:
            info = procs.get(pid)
            if info:
                rss_kb += info["rss"]

        ram_pct = (rss_kb / mem_kb) * 100
        cpu_pct = 0.0
        if prev and pids:
            delta_total = max(now_ticks - prev.get("ticks", now_ticks), 1)
            delta_proc = 0
            for pid in pids:
                if pid in prev.get("procs", {}) and pid in snapshot["procs"]:
                    delta_proc += max(snapshot["procs"][pid] - prev["procs"][pid], 0)
            cpu_pct = (delta_proc / delta_total) * 100

        ide_class = class_name or ((best or {}).get("class") or "")
        rows.append(
            {
                "name": display_name(project, client),
                "workspace": workspace,
                "address": address or "",
                "class": ide_class,
                "icon": ide_icon_name(ide_class),
                "ram": ram_pct,
                "cpu": cpu_pct,
            }
        )

    return rows, snapshot


class GrindPanel:
    def __init__(self) -> None:
        self.prev = None
        # icon, name, workspace text, ram text, cpu text, workspace, ram, cpu, address
        self.store = Gtk.ListStore(str, str, str, str, str, int, float, float, str)
        self.default_sort = (5, Gtk.SortType.ASCENDING)
        self.window = None
        self.stats_started = False
        self.loop = None
        self.refresh_source = 0
        self.cpu_source = 0

    def build(self) -> None:
        if self.window:
            return

        GLib.set_prgname("grind-panel")
        provider = Gtk.CssProvider()
        provider.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(),
            provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
        )

        self.window = Gtk.Window(title="Grind")
        self.window.set_default_size(640, 420)
        self.window.connect("close-request", self.on_close)
        self.window.connect("map", self.on_map)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        box.add_css_class("panel")
        title = Gtk.Label(label="Grind", xalign=0)
        title.add_css_class("title")
        box.append(title)

        view = Gtk.TreeView(model=self.store)
        view.add_css_class("table")
        view.set_activate_on_single_click(False)
        view.get_selection().set_mode(Gtk.SelectionMode.BROWSE)
        view.connect("row-activated", self.on_row_activated)
        self.view = view
        icon_renderer = Gtk.CellRendererPixbuf()
        icon_column = Gtk.TreeViewColumn("", icon_renderer, icon_name=0)
        icon_column.set_sizing(Gtk.TreeViewColumnSizing.FIXED)
        icon_column.set_fixed_width(36)
        icon_column.set_sort_column_id(0)
        view.append_column(icon_column)

        sort_ids = {1: 1, 2: 5, 3: 6, 4: 7}
        for index, heading in enumerate(("Name", "Workspace", "RAM %", "CPU %"), start=1):
            renderer = Gtk.CellRendererText()
            if index >= 2:
                renderer.set_property("xalign", 1.0 if index > 2 else 0.5)
            column = Gtk.TreeViewColumn(heading, renderer, text=index)
            column.set_expand(index == 1)
            column.set_sort_column_id(sort_ids[index])
            view.append_column(column)

        self.default_sort = (5, Gtk.SortType.ASCENDING)

        scroll = Gtk.ScrolledWindow()
        scroll.set_vexpand(True)
        scroll.set_can_focus(False)
        scroll.set_child(view)
        box.append(scroll)

        hint = Gtk.Label(label="Tab or Alt+Tab switches project. Enter opens it. Esc closes the panel", xalign=0)
        hint.add_css_class("hint")
        box.append(hint)

        self.window.set_child(box)
        controller = Gtk.EventControllerKey()
        controller.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        controller.connect("key-pressed", self.on_key)
        self.window.add_controller(controller)

    def on_key(self, _controller, keyval, _keycode, state) -> bool:
        shift = bool(state & Gdk.ModifierType.SHIFT_MASK)
        if keyval == Gdk.KEY_Escape:
            self.hide()
            return True
        if keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter):
            self.activate_selected()
            return True
        if keyval in (Gdk.KEY_Tab, Gdk.KEY_ISO_Left_Tab, Gdk.KEY_Down, Gdk.KEY_Up):
            reverse = shift or keyval in (Gdk.KEY_ISO_Left_Tab, Gdk.KEY_Up)
            self.move_selection(-1 if reverse else 1)
            return True
        return False

    def on_close(self, *_args) -> bool:
        self.hide()
        return True

    def on_map(self, *_args) -> None:
        return

    def refresh_visible(self) -> bool:
        if not self.visible():
            return False
        self.show_skeleton()
        self.load_stats()
        return False

    def visible(self) -> bool:
        return bool(self.window and self.window.get_visible())

    def show(self) -> None:
        self.build()
        if self.store.iter_n_children(None) == 0:
            self.show_skeleton()
        self.stats_started = True
        self.window.present()
        self.select_address("")
        self.view.grab_focus()
        GLib.idle_add(self.refresh_visible)
        if self.refresh_source:
            GLib.source_remove(self.refresh_source)
        self.refresh_source = GLib.timeout_add_seconds(2, self.refresh)

    def hide(self) -> None:
        if self.refresh_source:
            GLib.source_remove(self.refresh_source)
            self.refresh_source = 0
        if self.cpu_source:
            GLib.source_remove(self.cpu_source)
            self.cpu_source = 0
        if self.window:
            self.window.set_visible(False)

    def toggle(self) -> None:
        if self.visible():
            self.hide()
        else:
            self.show()

    def quit(self) -> None:
        self.hide()
        if self.loop:
            self.loop.quit()

    def on_row_activated(self, view, path, _column) -> None:
        model = view.get_model()
        tree_iter = model.get_iter(path)
        self.view.get_selection().select_iter(tree_iter)
        self.activate_selected()

    def selected_address(self) -> str:
        model, tree_iter = self.view.get_selection().get_selected()
        if tree_iter is None:
            return ""
        return model.get_value(tree_iter, 8) or ""

    def select_address(self, address: str) -> None:
        chosen = None
        tree_iter = self.store.get_iter_first()
        first = tree_iter
        while tree_iter is not None:
            if address and self.store.get_value(tree_iter, 8) == address:
                chosen = tree_iter
                break
            tree_iter = self.store.iter_next(tree_iter)
        if chosen is None:
            chosen = first
        if chosen is not None:
            path = self.store.get_path(chosen)
            self.view.get_selection().select_path(path)
            self.view.set_cursor(path, None, False)
            self.view.scroll_to_cell(path, None, False, 0.0, 0.0)

    def move_selection(self, step: int) -> None:
        selection = self.view.get_selection()
        model, tree_iter = selection.get_selected()
        count = self.store.iter_n_children(None)
        if count <= 0:
            return
        if tree_iter is None:
            index = 0 if step > 0 else count - 1
        else:
            index = (self.store.get_path(tree_iter).get_indices()[0] + step) % count
        path = Gtk.TreePath.new_from_indices([index])
        selection.select_path(path)
        self.view.set_cursor(path, None, False)
        self.view.scroll_to_cell(path, None, False, 0.0, 0.0)

    def activate_selected(self) -> None:
        model, tree_iter = self.view.get_selection().get_selected()
        if tree_iter is None:
            return
        workspace = model.get_value(tree_iter, 5)
        address = model.get_value(tree_iter, 8) or ""
        name = model.get_value(tree_iter, 1) or ""
        if name == "No grind session" or (not address and not workspace):
            return
        focus_project(workspace, address)
        self.hide()

    def show_skeleton(self) -> bool:
        selected = self.selected_address()
        mapping = read_lines(MAP_FILE)
        addresses = read_lines(WINDOWS_FILE)
        clients = {c.get("address"): c for c in hypr_clients()}
        self.store.clear()
        if not mapping:
            self.store.append(["", "No grind session", "-", "-", "-", 0, 0.0, 0.0, ""])
            self.select_address("")
            return False
        for index, line in enumerate(mapping):
            parts = line.split(None, 1)
            workspace = parts[0] if parts else "?"
            project = parts[1] if len(parts) > 1 else line
            address = addresses[index] if index < len(addresses) else ""
            client = clients.get(address) if address else None
            class_name = ((client or {}).get("class") or "").lower()
            workspace_id = int(workspace) if str(workspace).isdigit() else 0
            self.store.append(
                [
                    ide_icon_name(class_name),
                    display_name(project, client),
                    str(workspace),
                    "…",
                    "…",
                    workspace_id,
                    0.0,
                    0.0,
                    address or "",
                ]
            )
        self.store.set_sort_column_id(*self.default_sort)
        self.select_address(selected)
        return False

    def load_stats(self) -> bool:
        if not self.visible():
            return False
        self.refresh()
        if self.cpu_source:
            GLib.source_remove(self.cpu_source)
        self.cpu_source = GLib.timeout_add(350, self.refresh_cpu_once)
        return False

    def refresh_cpu_once(self) -> bool:
        self.cpu_source = 0
        if self.visible():
            self.refresh()
        return False

    def refresh(self) -> bool:
        if not self.visible():
            self.refresh_source = 0
            return False
        selected = self.selected_address()
        rows, self.prev = collect_rows(self.prev)
        sort_state = self.store.get_sort_column_id()
        if isinstance(sort_state, tuple):
            sort_column, sort_order = sort_state
        else:
            sort_column, sort_order = sort_state, Gtk.SortType.ASCENDING
        self.store.clear()
        if not rows:
            self.store.append(["", "No grind session", "-", "-", "-", 0, 0.0, 0.0, ""])
        for row in rows:
            workspace = int(row["workspace"]) if str(row["workspace"]).isdigit() else 0
            self.store.append(
                [
                    row.get("icon") or "",
                    row["name"],
                    str(row["workspace"]),
                    f"{row['ram']:.1f}",
                    f"{row['cpu']:.1f}",
                    workspace,
                    float(row["ram"]),
                    float(row["cpu"]),
                    row.get("address") or "",
                ]
            )
        if sort_column is None or sort_column < 0:
            sort_column, sort_order = getattr(self, "default_sort", (5, Gtk.SortType.ASCENDING))
        # Toggle order so GTK resorts the refilled rows.
        flipped = Gtk.SortType.DESCENDING if sort_order == Gtk.SortType.ASCENDING else Gtk.SortType.ASCENDING
        self.store.set_sort_column_id(sort_column, flipped)
        self.store.set_sort_column_id(sort_column, sort_order)
        self.select_address(selected)
        return True


def focus_project(workspace, address: str | None) -> None:
    if address:
        subprocess.run(
            ["hyprctl", "eval", f'hl.dispatch(hl.dsp.focus({{ window = "address:{address}" }}))'],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    if workspace and str(workspace).isdigit():
        subprocess.run(
            ["hyprctl", "eval", f"hl.dispatch(hl.dsp.focus({{ workspace = {int(workspace)} }}))"],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


def send_command(command: str) -> bool:
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.settimeout(0.12)
            sock.connect(str(SOCK_FILE))
            sock.sendall(command.encode("utf-8"))
        return True
    except OSError:
        return False


def acquire_lock():
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    handle = open(LOCK_FILE, "w", encoding="utf-8")
    try:
        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        handle.close()
        return None
    handle.write(str(os.getpid()))
    handle.flush()
    return handle


def run_server(show: bool) -> None:
    lock = acquire_lock()
    if lock is None:
        command = "show" if show else "noop"
        for _ in range(25):
            if send_command(command):
                return
            time.sleep(0.02)
        return

    if SOCK_FILE.exists():
        SOCK_FILE.unlink()

    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.bind(str(SOCK_FILE))
    server.listen(8)
    server.setblocking(False)

    load_gtk()
    Gtk.init()
    panel = GrindPanel()
    panel.build()
    panel.show_skeleton()
    panel.window.realize()
    loop = GLib.MainLoop()
    panel.loop = loop

    def on_socket(_fd, _condition) -> bool:
        while True:
            try:
                conn, _addr = server.accept()
            except BlockingIOError:
                break
            with conn:
                conn.settimeout(0.2)
                try:
                    command = conn.recv(32).decode("utf-8", "replace").strip()
                except OSError:
                    command = ""
            if command == "toggle":
                panel.toggle()
            elif command == "show":
                panel.show()
            elif command == "hide":
                panel.hide()
            elif command == "quit":
                panel.quit()
        return True

    GLib.io_add_watch(server.fileno(), GLib.IO_IN, on_socket)
    if show:
        panel.show()
    notify_ready()
    try:
        loop.run()
    finally:
        panel.hide()
        server.close()
        if SOCK_FILE.exists():
            SOCK_FILE.unlink()
        lock.close()


def daemonize() -> bool:
    """Return True in the parent after the child server is reachable."""
    ready_read, ready_write = os.pipe()
    pid = os.fork()
    if pid > 0:
        os.close(ready_write)
        os.read(ready_read, 1)
        os.close(ready_read)
        os.waitpid(pid, 0)
        return True

    os.close(ready_read)
    os.setsid()
    if os.fork() > 0:
        os.close(ready_write)
        os._exit(0)

    devnull = os.open(os.devnull, os.O_RDWR)
    os.dup2(devnull, 0)
    os.dup2(devnull, 1)
    os.dup2(devnull, 2)
    if devnull > 2:
        os.close(devnull)
    # Child continues into the GTK server. The pipe stays open until the socket is bound.
    daemonize.ready_write = ready_write
    return False


def notify_ready() -> None:
    ready_write = getattr(daemonize, "ready_write", None)
    if ready_write is None:
        return
    try:
        os.write(ready_write, b"1")
    except OSError:
        pass
    os.close(ready_write)
    daemonize.ready_write = None


def main() -> None:
    args = set(sys.argv[1:])
    if "--quit" in args:
        send_command("quit")
        return

    daemon = "--daemon" in args
    command = "noop" if daemon else "toggle"
    if send_command(command):
        return

    if daemonize():
        if not daemon:
            for _ in range(40):
                if send_command("toggle"):
                    return
                time.sleep(0.02)
        return

    run_server(show=False)


if __name__ == "__main__":
    main()
