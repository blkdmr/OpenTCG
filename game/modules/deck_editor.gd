@abstract
class_name DeckEditor
extends Control
## The full-window deck screen.

@warning_ignore("unused_signal")
signal closed
@warning_ignore("unused_signal")
signal decks_changed


## Called once. The catalog maps card IDs to {"info": Dictionary, "texture": Texture2D}.
@abstract func setup(deck_library: DeckStore, card_catalog: Dictionary) -> void


## Shows the screen and takes keyboard focus.
@abstract func open() -> void


## Re-reads the library after its decks were replaced.
@abstract func reload() -> void


## Shows a message about loading or saving.
@abstract func show_status(text: String) -> void
