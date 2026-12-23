# itch.io release kit

This folder prepares **OpenTCG** as a downloadable, open-source card game framework for Godot. It is not a standalone game build.

## Build the upload

Run from the repository root:

```sh
python3 scripts/package-itch.py
```

Generated files:

- `OpenTCG-source.zip` — upload this file as the framework source. Extract it and import `OpenTCG/project.godot` in Godot 4.7+.
- `SHA256SUMS.txt` — SHA-256 checksum for the source ZIP.
- `screenshots/duel.png` — English duel in progress.

`itch-page.md` contains English store copy. `cover.png` is a 630 × 500 store cover, with editable vector source in `cover.svg`. Screenshots are actual runtime captures. They are also stored in `docs/screenshots/` in the repository.

The source ZIP includes shared components in `core/`, the editable game in `game/`, definitions and settings in `data/`, artwork in `assets/`, tests, documentation, licenses, and the website and packaging sources. Generated downloads and screenshots in this folder are ignored by Git; rerun the packaging command after source changes.

## Create the itch.io page

1. Create a project at [itch.io/game/new](https://itch.io/game/new), initially in **Draft**.
2. Use **OpenTCG — Open-source Card Game Framework for Godot** as the title and **Game assets** as the classification. Select **Downloadable** as the kind of project. Describe it as an open-source card game framework, with Godot 4.7+ required.
3. Paste the description from `itch-page.md`. Suggested tags: `godot`, `framework`, `card-game`, `2d`, `open-source`.
4. Upload `OpenTCG-source.zip`. Label it **Editable Godot project (source)**. It is not a browser build; leave the browser-play option off. Do not label it as a standalone platform executable.
5. Add the PNGs from `screenshots/` to the gallery. Use `cover.png` as the cover image and choose pricing before publishing.
6. Link the repository and, once deployed, `https://blkdmr.github.io/card-game-template/`.
7. Complete the page's AI disclosure accurately for the material you publish. This preparation used AI assistance for code and English copy; screenshots show the running project and the included card art is credited to Kenney.
8. Preview the page, download its ZIP, extract it, and run the main scene and both test runners in Godot. Publish when the listing is ready.

No itch.io page, account connection, upload, or public publication is performed by the packaging script.

See [VALIDATION.md](VALIDATION.md) for the local test results and remaining platform checks.

## Final release check

- Import the extracted project without the repository's `.godot` cache.
- Press F5; play a resource, end the turn, and confirm the computer responds.
- Try all three AI difficulties on a new match.
- Run `tests/test_duel.gd` and `tests/test_duel_scene.gd`.
- Confirm cards load from JSON and the editor reports no script errors.
- Keep both MIT license files, the artwork credits and the BoldPixels font attribution and license link with the download.

Official references: [itch.io project setup](https://itch.io/docs/creators/getting-started), [quality guidelines](https://itch.io/docs/creators/quality-guidelines).
