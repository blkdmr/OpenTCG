# Local release validation

Validated with **Godot 4.7.2 stable on Linux**.

- Editor import and resource-reference check: no script errors; reference check reported zero errors and zero warnings.
- Existing duel rules suite: **40,917 checks, zero failures**, including 250 automatic games.
- Existing duel scene suite: zero failures. A rendered run also exercised mouse dragging and selection.
- Fresh ZIP extraction: editor import succeeded; the duel scene checks, interaction sandbox, and FreeCell menu all exited successfully.
- JSON card data loaded in the original project and the freshly extracted project.
- New screenshots: actual runtime captures at **1536 × 820**. Duel actions used the normal legal-action system; the FreeCell deal uses seed **123456**.
- Static website rendered in Firefox at desktop and mobile widths. All local styles, images, and the source download returned HTTP 200. The served ZIP matched the release ZIP byte for byte.
- Cover: **630 × 500 PNG**, with SVG source.

The scripted session that entered a full FreeCell game emitted ObjectDB/resource cleanup warnings on exit. No gameplay script error appeared in that run; the standalone menu smoke check exited cleanly. This preparation does not change FreeCell's existing resource lifetime code.

Only Linux/Godot and local website rendering were checked. No Windows/macOS executables or Web game export are supplied. GitHub Pages deployment and the itch.io upload remain to be performed in the owner's accounts.
