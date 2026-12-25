#!/usr/bin/env python3
"""Build the OpenTCG source framework and stage the GitHub Pages assets."""

from pathlib import Path
import hashlib
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[1]
release = ROOT / "release"
release.mkdir(exist_ok=True)
archive = release / "OpenTCG.zip"
files = [ROOT / name for name in (
    "project.godot", "export_presets.cfg", "README.md", "LICENSE.md", "MULTIPLAYER.md",
    "scripts/test-gdsync.py", "scripts/setup-godot.py",
)]
for directory in ("core", "game", "data", "assets", "addons", "docs", "tests"):
    files.extend(path for path in (ROOT / directory).rglob("*") if path.is_file())

with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
    for path in sorted(files):
        if path.suffix == ".tmp" or path.relative_to(ROOT).as_posix().casefold() == "addons/gd-sync/keys.cfg":
            continue
        output.write(path, Path("OpenTCG") / path.relative_to(ROOT))

screenshots = ROOT / "docs/screenshots"
shutil.copytree(screenshots, release / "screenshots", dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(".*", "*.import"))
shutil.copytree(screenshots, ROOT / "site/assets/screenshots", dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(".*", "*.import"))
site_assets = ROOT / "site/assets"
for source in ("src/resource.svg", "src/soldier.svg", "cpu-avatar.svg"):
    shutil.copy2(ROOT / "assets" / source, site_assets / Path(source).name)
font_dir = site_assets / "font"
font_dir.mkdir(exist_ok=True)
shutil.copy2(ROOT / "assets/font/BoldPixels.ttf", font_dir / "BoldPixels.ttf")
font_credit = (ROOT / "assets/font/README.md").read_text().replace("Y\u016bki", "Yuki")
(font_dir / "README.md").write_text(font_credit, encoding="ascii")
for download in (ROOT / "site/downloads").glob("*.zip"):
    download.unlink()
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
(release / "SHA256SUMS.txt").write_text(f"{digest}  {archive.name}\n")
print(f"Created {archive.relative_to(ROOT)} ({archive.stat().st_size:,} bytes)")
print("Prepared release/screenshots and site assets. Website downloads use itch.io.")
