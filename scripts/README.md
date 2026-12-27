# Package OpenTCG

From the repository root, with Python 3 (standard library only):

```sh
python3 scripts/package-itch.py
```

This produces `release/OpenTCG.zip`, `release/SHA256SUMS.txt` and release screenshots. The website is maintained directly in `site/` and does not use this script. Website downloads link to [itch.io](https://blkdmr.itch.io/opentcg); the archive is not copied into the site.

The archive contains the editable Godot project: `project.godot`, `export_presets.cfg`, `core/`, `game/`, `data/`, `assets/`, `addons/`, `docs/`, `tests/`, the SDK test/setup helpers, the multiplayer plan, and the README with licenses and credits. Godot `.uid` and `.import` sidecars are preserved. Website sources, GitHub configuration, packaging scripts, Git metadata, Godot caches and temporary files are excluded. The supplied GD-Sync addon and notices are included. Its real `keys.cfg` is always excluded; the configuration example contains no credentials. Native exports include a local key file only when the project owner deliberately provides one.

Run all [test runners](../docs/TESTING.md) in the repository before packaging. Before distributing, extract into a fresh directory, import `project.godot` in Godot 4.7.2 and run `game/board/main.tscn` and the included runners. Confirm card data loads and the editor reports no preview errors.

## Versioned repository archives

For a versioned archive in `releases/`:

```sh
./scripts/create-release.sh X.Y.Z
```

On Windows:

```powershell
.\scripts\create-release.ps1 X.Y.Z
```

These scripts package the repository without caches or generated downloads, preserve import settings, and check the framework directories. They produce `releases/OpenTCG-vX.Y.Z-full.zip`. They do not tag, push or publish.
