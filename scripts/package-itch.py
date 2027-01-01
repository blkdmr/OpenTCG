#!/usr/bin/env python3
"""Build the OpenTCG source archive and release screenshots for itch.io."""

from pathlib import Path
import hashlib
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[1]
release = ROOT / "release"
release.mkdir(exist_ok=True)
archive = release / "OpenTCG.zip"
files = [ROOT / name for name in (
    "project.godot", "export_presets.cfg", "LICENSE.md", "zensical.toml",
    "docs/.gdignore", "docs/requirements.txt",
)]
for directory in ("core", "game", "modules", "data", "assets", "docs/guide"):
    files.extend(path for path in (ROOT / directory).rglob("*") if path.is_file())
# The profile module has its own repository and may be checked out here.
files = [path for path in files if ROOT / "modules/profile" not in path.parents]

with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
    output.write(ROOT / "RELEASE.md", "OpenTCG/README.md")
    for path in sorted(files):
        if path.suffix == ".tmp" or path.relative_to(ROOT).as_posix().casefold() == "addons/gd-sync/keys.cfg":
            continue
        output.write(path, Path("OpenTCG") / path.relative_to(ROOT))

screenshots = ROOT / "docs/screenshots"
shutil.copytree(screenshots, release / "screenshots", dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(".*", "*.import"))
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
(release / "SHA256SUMS.txt").write_text(f"{digest}  {archive.name}\n")
print(f"Created {archive.relative_to(ROOT)} ({archive.stat().st_size:,} bytes)")
print("Prepared release/screenshots. Website files are maintained separately in site/.")
