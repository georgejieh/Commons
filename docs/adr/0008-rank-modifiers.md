# ADR 0008: Rank modifiers

- Status: Accepted (2026-10-31)

## Context

Rank modifiers change what beats what. They must leave chains intact, and the classifier, comparator, move generator and bots must all read the same maps. Some modifiers hold for one seat or part of a trick, so a play on the table can outlive the map it was read under.

## Decision

- Comparisons use effective ranks. Chain adjacency always uses base ranks, so promoting 3s never breaks a straight.
- A play's strength comes from the effective-rank map of the seat that played it. "Your 2s rank as 3s" and "reversed for your plays only" change that seat's plays and nobody else's.
- When the maps change mid-trick, from a bomb or from a modifier being added or removed, `RoundState` refreshes the play on the table under its player's new map before the next action (`Pattern.rekeyed()`). After Cultural Revolution fires, a lower bomb beats the higher one just played, and the inversion ends with the trick.
- An effective-rank map is a byte per base rank. Promotion moves a rank to just above another and shifts the ranks between, so order is kept whichever way the map already runs.
- Maps may tie. Criticism Meeting gives 2s the same value as 3s, and the comparator's strict "higher" means neither beats the other.
- A chain's strength is its lowest rank's effective value. Under Promotion of the Masses a straight from 3 beats every other straight, because its lowest rank is the promoted one. Reversal stays consistent, because order flips for every rank.

## Consequences

- `SeatRules` holds one `RuleSet` and one map per seat, and the round asks it for the acting seat's.
- Changing how a chain is ranked under Promotion means choosing a different effective rank wherever a chain's `Pattern` is built: the classifier, the move generator's floor and `RoundState`'s refresh.
- Rejected: comparing every play under the current seat's map at comparison time, which would change a play's strength after it was made.
