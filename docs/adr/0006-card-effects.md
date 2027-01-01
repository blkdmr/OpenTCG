# ADR 0006: Card abilities as data

**Status:** Accepted by the project owner on 2027-01-01.

## Decision

- Keywords and effects are described in card JSON and resolved by the supplied rules module.
  `modules/rules/card_effects.gd` defines and checks the vocabulary; `match_rules.gd` gives it
  its meaning.
- Every effect goes through one queue. A card's own effects come first, in order, followed by
  the effects of the units that died, the active side first. Dead units leave play and the
  winner is checked after each effect. An action stops after 100 effects.
- Actions keep their shape: one card and one target. Only spells have a chosen target, and all
  the chosen targets of a spell are of the same kind. Unit effects use automatic targets.
- No effect is random, so the AI can simulate it from public information.
- `MatchState.catalog` holds the public card definitions, because summoning must also work when
  an engine only received a state. It is shared by copies and never sent to players.
- Rules modules can report unusable cards through the optional `RulesModule.card_errors()`.

## Consequences

- Cards that use only the earlier fields play exactly as before, with the same seeds.
- Protocol version 3 adds `max_health` and `keywords` to visible cards, and `damage` is no longer
  required for spells. Players with the earlier version cannot join.
- The module API version is unchanged, since the contract only gained an optional method.
- Blocking, responses during the opponent's turn and face-down cards remain out of scope. They
  need new phases in the state, protocol and board.

## Provenance

The idea of a broader engine came from the public feature list of
[Card Combat Engine](https://github.com/JavierIslas/Card-Combat-System), offered under AGPL-3.0
or a commercial license. This implementation is independent and extends the existing
`RulesEngine`. Only that project's README, commercial license text and file listing were
consulted; its source code, tests and API documentation were not read, and nothing was copied.
Contributors must keep it that way: code under those terms cannot be included in this MIT project.

Keywords are mechanics found in many card games. They use generic names, and all card names and
texts were written for OpenTCG. Do not add names, texts or artwork from existing games.
