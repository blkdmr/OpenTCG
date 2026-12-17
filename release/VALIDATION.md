# Local template validation

Validated after the directory reorganization on **2026-12-17**, with **Godot 4.7.2 stable on Linux**.

- Resource-reference checker: zero errors and zero warnings.
- Editor import: no script or resource errors.
- Rules suite: **40,917 checks, zero failures**, including 250 automatic games.
- Scene suite: zero failures; JSON definitions and artwork loaded, card views followed actions, and AI turns and restart cancellation passed.
- Fresh source ZIP extraction: editor import, the full rules suite and the rendered scene suite passed without the repository's Godot cache. The rendered run exercised mouse dragging and selection.
- Export preset: the template PCK built successfully, included all four JSON definitions, and started with all card textures loaded.
- Asset audit: 68 duplicate card images consolidated into `assets/cards/`; the remaining 75 asset PNGs have distinct contents. Unique optional slot artwork was preserved in `assets/spots/`.
- Moved source audit: game logic, resource identities and script UIDs preserved; only resource paths changed, alongside the user's existing factory scene edits.
- Documentation links and local website links: checked. The website and store copy describe the single editable starting game and the new directories.

No Windows/macOS executable or Web game export was tested. The PowerShell packaging script was updated for the new directories but was not executed on Linux. Website visual layout and public deployment were not revalidated as part of this reorganization. Packaging does not publish to GitHub Pages or itch.io.
