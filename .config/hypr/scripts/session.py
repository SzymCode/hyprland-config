#!/usr/bin/env python3
"""Remember open IDE projects and reopen them on their workspaces after a reboot.

session.py daemon   restore the previous Hyprland session once, then keep saving this one
session.py restore  reopen projects from the previous session that are not open now
session.py status   print the saved list
"""
from __future__ import annotations

import fcntl
import json
import os
import re
import select
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path
from urllib.parse import unquote, urlparse

HOME = Path.home()
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "hyprland-config"
STATE = STATE_DIR / "session.json"
PREVIOUS = STATE_DIR / "session-previous.json"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
INSTANCE = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")

# class: (command, storage file, index of the project name in the window title)
IDES = {
    "cursor": ("cursor", CONFIG / "Cursor/User/globalStorage/storage.json", -2),
    "antigravity-ide": ("antigravity-ide", CONFIG / "Antigravity IDE/User/globalStorage/storage.json", 0),
}
EVENTS = ("openwindow>>", "closewindow>>", "movewindowv2>>", "windowtitlev2>>")
# A reboot closes every window before Hyprland exits. Forget a window only after this long.
FORGET_AFTER = 60.0
DEBOUNCE = 2.0
RETRY = 10.0
RESTORE_TIMEOUT = 180.0
BOOT_WAIT = 30.0
LAUNCH_GAP = 1.0
REMOTE_SUFFIX = re.compile(r"\s*\[[^\]]+\]$")


def hyprctl(*args: str) -> str:
    result = subprocess.run(["hyprctl", *args], capture_output=True, text=True, timeout=10, check=False)
    return result.stdout


def notify(message: str, icon: str = "dialog-information") -> None:
    subprocess.run(["notify-send", "-a", "Session", "-i", icon, "Projects", message], check=False, timeout=10)


def ide_windows() -> list[dict]:
    try:
        clients = json.loads(hyprctl("clients", "-j"))
    except (ValueError, subprocess.TimeoutExpired):
        return []
    return [c for c in clients if str(c.get("class", "")).lower() in IDES]


def read_json(path: Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def write_json(path: Path, data: dict) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp, path)


def open_uris(cls: str) -> list[str]:
    """Folders and workspaces the IDE itself lists as open."""
    data = read_json(IDES[cls][1])
    state = data.get("windowsState") or {}
    entries = [*(state.get("openedWindows") or []), state.get("lastActiveWindow") or {}]
    uris = [e.get("folder") or (e.get("workspaceIdentifier") or {}).get("configURIPath") for e in entries]
    uris += [f.get("folderUri") for f in (data.get("backupWorkspaces") or {}).get("folders") or []]
    return list(dict.fromkeys(u for u in uris if isinstance(u, str) and u))


def is_workspace(uri: str) -> bool:
    return uri.endswith(".code-workspace")


def matches(uri: str, label: str) -> bool:
    remote = bool(REMOTE_SUFFIX.search(label))
    if remote == uri.startswith("file:"):
        return False
    name = unquote(urlparse(uri).path).rstrip("/").rsplit("/", 1)[-1]
    if is_workspace(uri):
        name = name.removesuffix(".code-workspace") + " (Workspace)"
    return REMOTE_SUFFIX.sub("", label) == name


def resolve(cls: str, title: str, uris: list[str]) -> str | None:
    parts = [p.strip() for p in title.split(" - ")]
    index = IDES[cls][2]
    if len(parts) < 2:
        return None
    # The usual position first, then anywhere else except the application name.
    for label in dict.fromkeys([parts[index], *parts]):
        for uri in uris:
            if matches(uri, label):
                return uri
    return None


class Watcher:
    def __init__(self, saved: list[dict]) -> None:
        self.saved = {(w["class"], w["uri"]): w for w in saved}
        self.known: dict[str, str] = {}
        self.missing: dict[tuple[str, str], float] = {}
        self.unresolved = False

    def update(self, now: float) -> None:
        current: dict[tuple[str, str], dict] = {}
        self.unresolved = False
        uris = {cls: open_uris(cls) for cls in IDES}
        for client in ide_windows():
            cls = client["class"].lower()
            address = client["address"]
            uri = resolve(cls, client.get("title", ""), uris[cls]) or self.known.get(address)
            if not uri:
                self.unresolved = True
                continue
            self.known[address] = uri
            workspace = (client.get("workspace") or {}).get("id") or 0
            old = self.saved.get((cls, uri))
            if workspace < 1:
                workspace = old["ws"] if old else 1
            current[(cls, uri)] = {"class": cls, "uri": uri, "ws": workspace}
        merged = dict(current)
        for key, window in self.saved.items():
            if key in current:
                self.missing.pop(key, None)
            elif now - self.missing.setdefault(key, now) < FORGET_AFTER:
                merged[key] = window
            else:
                self.missing.pop(key)
        if merged != self.saved:
            if not merged:
                write_json(PREVIOUS, self.payload())
            self.saved = merged
            self.save()

    def payload(self) -> dict:
        windows = sorted(self.saved.values(), key=lambda w: (w["ws"], w["class"], w["uri"]))
        return {"version": 1, "instance": INSTANCE, "saved_at": int(time.time()), "windows": windows}

    def save(self) -> None:
        write_json(STATE, self.payload())

    def run(self) -> None:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.connect(str(RUNTIME / "hypr" / INSTANCE / ".socket2.sock"))
            due: float | None = time.monotonic()
            buffer = b""
            while True:
                timeout = None if due is None else max(0.0, due - time.monotonic())
                if select.select([sock], [], [], timeout)[0]:
                    chunk = sock.recv(65536)
                    if not chunk:
                        return  # Hyprland is gone: keep the last saved list.
                    buffer += chunk
                    *lines, buffer = buffer.split(b"\n")
                    if any(line.decode(errors="replace").startswith(EVENTS) for line in lines):
                        soon = time.monotonic() + DEBOUNCE
                        due = soon if due is None else min(due, soon)
                    continue
                now = time.monotonic()
                self.update(now)
                waits = [FORGET_AFTER - (now - since) for since in self.missing.values()]
                if self.unresolved:
                    waits.append(RETRY)
                due = now + max(0.5, min(waits)) if waits else None


def valid(windows: object) -> list[dict]:
    return [w for w in windows if isinstance(w, dict) and w.get("class") in IDES
            and isinstance(w.get("uri"), str) and isinstance(w.get("ws"), int)] if isinstance(windows, list) else []


def launch(cls: str, uri: str) -> None:
    kind = "--file-uri" if is_workspace(uri) else "--folder-uri"
    subprocess.Popen([IDES[cls][0], "--new-window", kind, uri], start_new_session=True,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def restore(windows: list[dict]) -> None:
    before = ide_windows()
    problems = []
    pending: list[dict] = []
    for window in windows:
        cls, uri = window["class"], window["uri"]
        if any(c["class"].lower() == cls and resolve(cls, c.get("title", ""), [uri]) for c in before):
            continue
        if uri.startswith("file:") and not Path(unquote(urlparse(uri).path)).exists():
            problems.append(f"Missing: {unquote(urlparse(uri).path)}")
        elif not shutil.which(IDES[cls][0]):
            problems.append(f"Command not found: {IDES[cls][0]}")
        else:
            pending.append(window)
    opened = bool(pending)
    placed = {c["address"] for c in before}
    # Several folders in one command become a single multi-root window, so start them one by one.
    # The first call boots the IDE; the next ones wait for its window and join that process.
    queues = {cls: [w for w in pending if w["class"] == cls] for cls in IDES}
    ready_at = {cls: 0.0 for cls in IDES}
    booting: dict[str, float] = {}
    deadline = time.monotonic() + RESTORE_TIMEOUT
    while pending and time.monotonic() < deadline:
        clients = ide_windows()
        now = time.monotonic()
        for cls, queue in queues.items():
            running = any(c["class"].lower() == cls for c in clients)
            waiting = not running and now - booting.get(cls, -BOOT_WAIT) < BOOT_WAIT
            if queue and now >= ready_at[cls] and not waiting:
                launch(cls, queue.pop(0)["uri"])
                ready_at[cls] = now + LAUNCH_GAP
                if not running:
                    booting[cls] = now
        for client in clients:
            if client["address"] in placed:
                continue
            cls = client["class"].lower()
            for window in pending:
                if window["class"] == cls and resolve(cls, client.get("title", ""), [window["uri"]]):
                    hyprctl("dispatch", f'hl.dsp.window.move({{ workspace = {window["ws"]}, follow = false, '
                                        f'window = "address:{client["address"]}" }})')
                    placed.add(client["address"])
                    pending.remove(window)
                    break
        time.sleep(0.5)
    problems += [f"Did not open: {unquote(w['uri'])}" for w in pending]
    if opened:
        # Refresh the grind widget and desk's project map.
        hyprctl("eval", "grind_detect()")
    if problems:
        notify("\n".join(problems), "dialog-warning")


def daemon() -> None:
    lock = open(RUNTIME / f"hypr-session.{INSTANCE}.lock", "w", encoding="utf-8")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return  # Started again by a config reload.
    state = read_json(STATE)
    windows = valid(state.get("windows"))
    if windows and state.get("instance") != INSTANCE:
        write_json(PREVIOUS, state)
        restore(windows)
    Watcher(windows).run()


def main() -> int:
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "status":
        for window in valid(read_json(STATE).get("windows")):
            print(f"{window['ws']:>3}  {window['class']:<16} {unquote(window['uri'])}")
        return 0
    if command not in ("daemon", "restore"):
        print(__doc__, file=sys.stderr)
        return 2
    if not INSTANCE:
        print("Hyprland is not running", file=sys.stderr)
        return 1
    if command == "daemon":
        daemon()
        return 0
    windows = valid(read_json(PREVIOUS).get("windows"))
    if windows:
        restore(windows)
    else:
        notify("No previous session saved")
    return 0


if __name__ == "__main__":
    sys.exit(main())
