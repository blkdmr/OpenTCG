# Package OpenTCG

From the repository root, with Python 3 (standard library only):

```sh
python3 scripts/package-itch.py
```

This produces `release/OpenTCG.zip`, `release/SHA256SUMS.txt`, release screenshots, and the website's screenshots, artwork and font. Website downloads link to [itch.io](https://blkdmr.itch.io/opentcg); the archive is not copied into the site.

The archive contains only the editable Godot project: `project.godot`, `core/`, `game/`, `data/`, `assets/`, and the README with licenses and credits. Godot `.uid` and `.import` sidecars are preserved. Website sources, GitHub configuration, packaging scripts, tests, separate documentation, export presets, Git metadata, Godot caches and temporary files are excluded.

Run both test runners in the repository before packaging. Before distributing, extract into a fresh directory, import `project.godot` in Godot 4.7+ and run `game/board/main.tscn`. Confirm card data loads and the editor reports no preview errors. See [the release kit](../release/README.md).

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
