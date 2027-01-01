# Decks

Open **Manage decks** from the main menu to create, rename, duplicate or delete decks,
search the catalog, filter by card type and change copy counts.

![Deck builder](images/deck-management.webp)

Press **Use this deck** to select the deck for your next match. A deck needs at least the
opening hand plus one card (6 with the default settings). There is no maximum size or copy
limit.

## Saved data

Decks are saved automatically to `user://decks.json` on the player's device. On first
launch, the **Starter deck** is built from each card's `copies` value. Changing `copies`
later does not rewrite saved decks.

## Customize

| To change | Edit |
| --- | --- |
| Deck rules, for example a copy limit | `validation_error()` in `modules/decks/deck_library.gd` |
| Save format | `modules/decks/deck_library.gd` |
| Search, filters and buttons | `modules/decks/deck_manager.gd` |
| Layout | `modules/decks/deck_manager.tscn` |
