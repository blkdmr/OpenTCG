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
    "project.godot", "export_presets.cfg", "LICENSE.md", "docs/.gdignore",
    # Needed to build the server image.
    ".dockerignore", "scripts/setup-godot.py",
)]
for directory in ("core", "client", "server", "shared", "modules", "data", "assets", "docs/guide",
                  "addons/com.heroiclabs.nakama"):
    files.extend(path for path in (ROOT / directory).rglob("*") if path.is_file())
# Left by compiling the Nakama code without Docker.
files = [path for path in files if not {"node_modules", "build"} & set(path.relative_to(ROOT).parts)]

with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
    output.write(ROOT / "RELEASE.md", "OpenTCG/README.md")
    for path in sorted(files):
        if path.suffix == ".tmp" or path.name == ".env":
            continue
        output.write(path, Path("OpenTCG") / path.relative_to(ROOT))

screenshots = ROOT / "docs/screenshots"
shutil.copytree(screenshots, release / "screenshots", dirs_exist_ok=True,
                ignore=shutil.ignore_patterns(".*", "*.import"))
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
(release / "SHA256SUMS.txt").write_text(f"{digest}  {archive.name}\n")
print(f"Created {archive.relative_to(ROOT)} ({archive.stat().st_size:,} bytes)")
print("Prepared release/screenshots. Website files are maintained separately in site/.")
