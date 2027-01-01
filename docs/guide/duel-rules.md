# Rules of the included duel

These are the starting rules. Change them as you like.

## Setup

Each player starts with 20 life and 5 cards. Both roll a die, and the higher roll goes first.

## A turn

1. **Start.** Your energy refills, your units become ready and you draw one card.
2. **Main phase.** Play cards:
    - **Resource:** +1 maximum energy and +1 energy. One per turn, up to 10.
    - **Unit:** pay its cost and put it on the battlefield, up to 4 units.
    - **Spell:** pay its cost and resolve its effects, such as damage to an enemy.
3. **Combat.** Each ready unit may attack once.
4. **End.** The turn passes to your opponent.

## Combat

- A unit cannot attack on the turn it enters play.
- While the opponent has units, you must attack one of them, not the player.
- Two units damage each other at the same time.
- Damage stays on a unit. At 0 health it goes to the graveyard.

[Keywords](cards.md#keywords) change these rules for single units.

## Effects

- Effects resolve one at a time, in the order written on the card.
- After each effect, dead units go to the graveyard. Their death effects resolve last, those of
  the active player first.
- To cast a spell on your own unit, select the spell and click the unit, or drag it there.
- An action stops after 100 effects, so that cards cannot trigger each other forever.

## Winning

You win when the opponent reaches 0 life, cannot draw because their deck is empty, or
surrenders. If both players reach 0 together, the active player wins. A card drawn with a full hand (10 cards) goes to the graveyard.

## Change the numbers

Open `data/match_config.tres` in the Inspector:

| Setting | Default |
| --- | ---: |
| `starting_life` | 20 |
| `starting_hand` | 5 |
| `hand_limit` | 10 |
| `board_limit` | 4 |
| `energy_limit` | 10 |

The supplied table has room for at most four units per side.
