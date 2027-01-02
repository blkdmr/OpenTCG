# Package OpenTCG

From the repository root, with Python 3 (standard library only):

```sh
python3 scripts/package-itch.py
```

This produces `release/OpenTCG.zip`, `release/SHA256SUMS.txt` and release screenshots. The website is maintained directly in `site/` and does not use this script. Website downloads link to [itch.io](https://blkdmr.itch.io/opentcg); the archive is not copied into the site.

All source archives package the root `RELEASE.md` as their project-root `README.md`.

The archive contains the editable Godot project: `project.godot`, `export_presets.cfg`, `core/`, `client/`, `server/`, `shared/`, `modules/`, the Nakama SDK in `addons/com.heroiclabs.nakama/`, `data/`, `assets/`, the user guide (`docs/guide/`), and the README with licenses and credits. Godot `.uid` and `.import` sidecars are preserved. The rest of `docs/`, plus `scripts/` (except `setup-godot.py`, which the server image needs), `tests/` and the rest of `addons/`, website sources, GitHub configuration, Git metadata, Godot caches and temporary files are excluded. Files named `.env` are always left out.

Run all [test runners](../docs/TESTING.md) in the repository before packaging. Before distributing, extract into a fresh directory, import `project.godot` in Godot 4.7.2 and run `client/board/main.tscn`. Confirm card data loads and the editor reports no preview errors.

## Modules

```sh
python3 scripts/package-module.py enemy_ai
```

This produces `release/<id>-<version>.zip` with the contents of `modules/enemy_ai/`, to extract into an emptied module folder. It refuses modules that would clash with another version installed next to them.

## Versioned repository archives

For a versioned archive in `releases/`:

```sh
./scripts/create-release.sh X.Y.Z
```

On Windows:

```powershell
.\scripts\create-release.ps1 X.Y.Z
```

These scripts package the repository with the user guide but without the rest of `docs/`, `scripts/`, `tests/`, the rest of `addons/`, caches or generated downloads, preserve import settings, and check the framework directories. They produce `releases/OpenTCG-vX.Y.Z-full.zip`. They do not tag, push or publish.
