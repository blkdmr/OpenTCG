#!/usr/bin/env python3
"""Build the editable itch.io template and stage the GitHub Pages downloads."""

from pathlib import Path
import hashlib
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[1]
release = ROOT / "release"
release.mkdir(exist_ok=True)
archive = release / "card-game-template-source.zip"
files = [ROOT / name for name in (
    "project.godot", "main.tscn", "icon.svg", "icon.svg.import", "export_presets.cfg",
    "README.md", "LICENSE.md", ".gitignore", ".gitattributes",
    "scripts/package-itch.py", ".github/workflows/pages.yml",
    "release/.gdignore", "release/README.md", "release/itch-page.md", "release/VALIDATION.md",
    "release/cover.svg", "release/cover.png",
    "site/.gdignore", "site/README.md", "site/index.html", "site/style.css", "site/favicon.svg",
)]
for directory in ("addons", "main", "example1", "freecell", "docs", "tests"):
    files.extend(path for path in (ROOT / directory).rglob("*") if path.is_file())

with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
    for path in sorted(files):
        if path.suffix == ".tmp":
            continue
        output.write(path, Path("card-game-template") / path.relative_to(ROOT))

screenshots = ROOT / "addons/card-framework/screenshots"
shutil.copytree(screenshots, release / "screenshots", dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(".*", "*.import"))
shutil.copytree(screenshots, ROOT / "site/assets/screenshots", dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(".*", "*.import"))
downloads = ROOT / "site/downloads"
downloads.mkdir(exist_ok=True)
shutil.copy2(archive, downloads / archive.name)
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
(release / "SHA256SUMS.txt").write_text(f"{digest}  {archive.name}\n")
print(f"Created {archive.relative_to(ROOT)} ({archive.stat().st_size:,} bytes)")
print("Prepared release/screenshots and site assets/downloads.")
