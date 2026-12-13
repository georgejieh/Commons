# ADR 0019: What reeducation does

- Status: Accepted (2026-11-05).

## Context

When Denunciation crosses its mid band, the player is "sent to reeducation, losing the private plot and returning changed". Two things were undefined: what the player misses, and what "changed" means. The run-state table (`SET_END -> REEDUCATION -> SET_INTRO`, in [docs/ARCHITECTURE.md](../ARCHITECTURE.md)) treats reeducation as taking the place of the shop visit after a Set.

## Decision

- **Reeducation replaces the shop visit.** After the Set in which Denunciation crossed mid, the player sees the reeducation screen instead of the state store. The next Set is played as normal.
- **The plot is emptied and one Cadre is exchanged.** `RunShopVisit.reeducate` clears the private plot, then `Reeducation.change_cadre` swaps one held Cadre, in its slot, for a Cadre the player does not hold, drawn at random from the exchange pool on the `events` stream. Nothing is exchanged when the player holds no Cadre or the pool has none left.
- `RunLoop.open_shop` enters `REEDUCATION` when `reeducation_due` is set, waits on `Awaiting.REEDUCATION`, and `next_set` leaves.

## Consequences

- It uses the run-state table and the Cadres that already exist, and keeps "return changed" inside the game rules, not only in text.
- The exchange rule is one function, so changing it touches that function and the screen's text.
- Rejected: skipping a whole Set (harsher; it pays nothing, costs nothing for a missed Quota, and ends the Year if the Set is the boss).
- Rejected: adding a permanent reeducation modifier (needs a new modifier pool and an inventory field).
- Rejected: changing nothing beyond the lost plot.
