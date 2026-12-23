# Package OpenTCG

From the repository root, with Python 3 (standard library only):

```sh
python3 scripts/package-itch.py
```

This produces `release/OpenTCG-source.zip`, `release/SHA256SUMS.txt`, release screenshots, and the website's screenshots, artwork and font. Website downloads link to [itch.io](https://blkdmr.itch.io/opentcg); the archive is not copied into the site.

The archive contains the editable project: `core/`, `game/`, `data/`, `assets/`, tests, documentation, licenses, and the website and packaging sources. Godot `.uid` and `.import` sidecars are preserved. Git metadata, Godot caches, temporary files and generated release/website output are excluded.

Before distributing, extract into a fresh directory, import `project.godot` in Godot 4.7+, run `game/board/main.tscn` and both test runners. Confirm card data loads and the editor reports no preview errors. See [the release kit](../release/README.md).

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
