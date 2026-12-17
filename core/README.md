# Shared card components

This directory contains the Card Framework 1.4.0 components used by the template. They are project source, with no plugin installation or activation step.

- `CardManager`: factory setup, container registration and movement history.
- `Card` / `DraggableObject`: card presentation, movement and interaction.
- `CardContainer`, `Hand`, `Pile`: containers, layout and drop hooks.
- `CardFactory` / `JsonCardFactory`: card creation and JSON/artwork loading.
- `DropZone`: drop detection.
- `CardFrameworkSettings` / `HistoryElement`: shared defaults and movement records.

These components have no dependency on the example's rules, data or artwork. The configured factory and game-specific subclasses live in `game/`; start there when customizing your game. Edit this directory for changes to shared card behavior.

See [Getting Started](../docs/GETTING_STARTED.md) and [the API](../docs/API.md). The [upstream changelog](../docs/CHANGELOG.md) documents the original framework; references to its addon and examples describe that project's historical layout.

Derived from [Card Framework](https://github.com/chun92/card-framework), by Hyunjoon Park and contributors. The original [MIT license](LICENSE) is preserved.
