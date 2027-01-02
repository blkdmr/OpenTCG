#!/usr/bin/env python3
"""Build release/<id>-<version>.zip for one module.

The archive holds the contents of the folder, to extract into an emptied module folder.
"""

from pathlib import Path
import configparser
import re
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SKIPPED = {".git", ".gitignore", ".env", "node_modules", "build", "tests"}

if len(sys.argv) != 2:
    sys.exit("Usage: python3 scripts/package-module.py <module folder, e.g. enemy_ai>")
module = ROOT / "modules" / sys.argv[1]
if module.parent != ROOT / "modules" or not (module / "module.cfg").is_file():
    sys.exit(f"No module at modules/{sys.argv[1]}")

manifest = configparser.ConfigParser()
manifest.read(module / "module.cfg", encoding="utf-8")
name, version = (manifest["module"][key].strip('"') for key in ("id", "version"))
if not all(re.fullmatch(r"[A-Za-z0-9][\w.-]*", value) for value in (name, version)):
    sys.exit("The id and version may contain only letters, digits, '.', '_' and '-'.")

files = [path for path in sorted(module.rglob("*"))
         if path.is_file() and path.suffix != ".tmp" and not SKIPPED & set(path.relative_to(module).parts)]
problems = []
for path in files:
    if path.suffix not in {".gd", ".tscn", ".tres"}:
        continue
    text = path.read_text(encoding="utf-8")
    if re.search(r"^\s*class_name\s", text, re.MULTILINE):
        problems.append(f"{path.relative_to(ROOT)}: remove class_name, it clashes with other versions")
    if "res://modules/" in text:
        problems.append(f"{path.relative_to(ROOT)}: use relative paths instead of res://modules/")
if problems:
    sys.exit("\n".join(problems))

release = ROOT / "release"
release.mkdir(exist_ok=True)
archive = release / f"{name}-{version}.zip"
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
    for path in files:
        output.write(path, path.relative_to(module))
print(f"Created {archive.relative_to(ROOT)} ({archive.stat().st_size:,} bytes)")
