# ADR 0012: What a Set summary counts

- Status: Accepted (2026-11-04). Revised 2026-11-15: Denounced counts forced passes ([ADR 0025](0025-meta-progression.md)).

## Context

Each Set's events are folded into a summary that counts, per villager family, how often the player fed, bombed, denounced and betrayed them. Villager memory, epilogues and the New Landlord read only these summaries. The design says villagers remember "what you did to them", but not which events count as feeding, denouncing or betraying.

## Decision

Count only what the player does to each villager, from events the game already has. `SummaryFold` folds one round's events into a `SetSummary`, and each count goes against the villager's family, taken from the table's seat-to-family mapping.

| Count | Trigger |
| --- | --- |
| Bombed | The player plays a bomb or rocket on a play the villager holds on the table |
| Betrayed | The player and the villager are both peasants, and the player beats the villager's play |
| Fed | The player, as a peasant, banked something into the Commons that round, and the villager's share is above zero |
| Denounced | The player's Anonymous Letter forces the villager to pass |

A bomb on a teammate's play counts as both bombed and betrayed.

## Consequences

- Summaries stay small: four counts per family per Set.
- If memory needs what villagers do to each other, the summary needs a second key and this record is superseded.
- Changing a trigger changes `SummaryFold` and the recount in its test, and nothing else.
- Rejected: counting what every seat does to every other seat, which makes a summary per pair of seats that nothing reads, and leaving the counts undefined, which leaves summaries with nothing to be checked against.
