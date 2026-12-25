#!/usr/bin/env python3
"""Install the pinned official desktop editor and matching export templates for CI."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import urllib.request
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--version", default="4.7.2")
parser.add_argument("--cache", type=Path, default=Path.home() / ".cache/opentcg-godot")
args = parser.parse_args()
args.cache.mkdir(parents=True, exist_ok=True)
tag = args.version + "-stable"
with urllib.request.urlopen(f"https://api.github.com/repos/godotengine/godot-builds/releases/tags/{tag}") as response:
    assets = {asset["name"]: asset for asset in json.load(response)["assets"]}


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download(name):
    asset = assets[name]
    digest = asset["digest"]
    if not digest.startswith("sha256:"):
        raise RuntimeError("Official SHA-256 metadata is missing: " + name)
    path = args.cache / name
    if path.exists() and sha256(path) == digest[7:]:
        return path
    urllib.request.urlretrieve(asset["browser_download_url"], path)
    if sha256(path) != digest[7:]:
        raise RuntimeError("Official asset checksum does not match: " + name)
    return path


windows = os.name == "nt"
editor_name = f"Godot_v{tag}_win64.exe.zip" if windows else f"Godot_v{tag}_linux.x86_64.zip"
editor_zip = download(editor_name)
bin_dir = args.cache / args.version / "bin"
bin_dir.mkdir(parents=True, exist_ok=True)
engine = bin_dir / (f"Godot_v{tag}_win64.exe" if windows else "godot")
with zipfile.ZipFile(editor_zip) as archive:
    filename = f"Godot_v{tag}_win64.exe" if windows else f"Godot_v{tag}_linux.x86_64"
    with archive.open(filename) as source, engine.open("wb") as target:
        shutil.copyfileobj(source, target)
    if windows:
        console = f"Godot_v{tag}_win64_console.exe"
        with archive.open(console) as source, (bin_dir / console).open("wb") as target:
            shutil.copyfileobj(source, target)
        engine = bin_dir / console
engine.chmod(0o755)

templates_zip = download(f"Godot_v{tag}_export_templates.tpz")
data_dir = Path(os.environ["APPDATA"]) / "Godot" if windows else Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))) / "godot"
templates_dir = data_dir / "export_templates" / (args.version + ".stable")
templates_dir.mkdir(parents=True, exist_ok=True)
selected = {"version.txt", "linux_release.x86_64", "linux_debug.x86_64", "windows_release_x86_64.exe", "windows_debug_x86_64.exe"}
with zipfile.ZipFile(templates_zip) as archive:
    for member in archive.namelist():
        name = Path(member).name
        if name in selected:
            path = templates_dir / name
            with archive.open(member) as source, path.open("wb") as target:
                shutil.copyfileobj(source, target)
            path.chmod(0o755)
if "GITHUB_PATH" in os.environ:
    with open(os.environ["GITHUB_PATH"], "a", encoding="utf-8") as file:
        file.write(str(bin_dir) + "\n")
if "GITHUB_ENV" in os.environ:
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as file:
        file.write("GODOT_EXECUTABLE=" + engine.as_posix() + "\n")
print(engine)
