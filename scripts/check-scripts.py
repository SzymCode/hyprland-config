#!/usr/bin/env python3
"""Find shortcuts, modules and units that point to scripts that do not exist.

check-scripts.py              check the repository (used in CI)
check-scripts.py --installed  check the files and programs on this computer
"""
from __future__ import annotations

import os
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / ".config"
EXTERNAL = ROOT / "scripts/external-scripts.txt"
COMMENTS = {".lua": "--", ".sh": "#", ".py": "#", ".conf": "#", ".service": "#", ".fish": "#", ".json": "//"}
HOME_PATH = re.compile(r"""(?:~|\$HOME|\$\{HOME\}|%h)/(\.config/[\w./-]+\.(?:sh|py))""")
SCRIPT_DIR = re.compile(r"""(?:HYPRSCRIPTS\s*\.\.\s*"|\$SCRIPTS|\$\{SCRIPTS\})/([\w-]+\.(?:sh|py))""")
COMMAND = re.compile(r"""exec_cmd\(\s*"([\w.-]+)[\s"]""")


def references() -> tuple[dict[str, str], dict[str, str]]:
    """Script paths relative to the home directory and program names, with the first place that uses them."""
    scripts: dict[str, str] = {}
    programs: dict[str, str] = {}
    for path in sorted(CONFIG.rglob("*")):
        if path.suffix not in COMMENTS or not path.is_file():
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith(COMMENTS[path.suffix]):
                continue
            where = f"{path.relative_to(ROOT)}:{number}"
            for match in HOME_PATH.finditer(line):
                scripts.setdefault(match.group(1), where)
            for match in SCRIPT_DIR.finditer(line):
                scripts.setdefault(f".config/hypr/scripts/{match.group(1)}", where)
            for match in COMMAND.finditer(line):
                programs.setdefault(match.group(1), where)
    return scripts, programs


def main() -> int:
    installed = "--installed" in sys.argv[1:]
    scripts, programs = references()
    external = {line.removeprefix("~/") for line in EXTERNAL.read_text().splitlines() if line.startswith("~/")}
    problems = []
    for rel, where in sorted(scripts.items()):
        base = Path.home() if installed else ROOT
        if not installed and rel in external:
            continue
        if not (base / rel).is_file():
            problems.append(f"{where}: ~/{rel} does not exist")
        elif not os.access(base / rel, os.X_OK):
            problems.append(f"{where}: ~/{rel} is not executable")
    if installed:
        problems += [f"{where}: {name} is not installed" for name, where in sorted(programs.items()) if not shutil.which(name)]
    else:
        problems += [f"{EXTERNAL.relative_to(ROOT)}: ~/{rel} is not used" for rel in sorted(external - set(scripts))]
        problems += [f"{EXTERNAL.relative_to(ROOT)}: ~/{rel} is in this repository" for rel in sorted(external) if (ROOT / rel).exists()]
    if not scripts:
        problems.append("no script references found")
    print("\n".join(problems) or f"{len(scripts)} scripts ok")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
