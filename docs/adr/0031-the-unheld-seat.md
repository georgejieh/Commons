# ADR 0031: Leaving the landlord's seat to others costs Famine

- Status: Accepted (2026-11-16)

## Context

The design says that early on the peasant route is clearly stronger, and that the run's systems slowly make the landlord route more tempting. Before this record, nothing did the second half: a player who never bid lost only what the seat would have scored.

The balance harness ([ADR 0027](0027-balance-harness.md)) needs mixed to survive more often than private, and private more often than collective. Collective never takes the seat, and it survived far more often than private. Tuning Quota targets, rewards, meter sources and prices did not fix this. Targets and rewards moved all three strategies together, and meter sources and prices decide how private dies without touching collective. None of them reads the seat.

## Decision

- The run counts Quotas in a row that ended without the player holding the landlord's seat in any round (`RunState.seatless_sets`). Holding it for one round, by a call, a grab, a rebid or keeping it from the round before, resets the count to zero. `YearClass.held_seat` reads a round's holder from its `SEAT_KEPT` or `SEAT_LOST` event.
- Past a grace, each such Quota adds Famine. With a grace of G Quotas and a count of N, the Quota costs N minus G steps, up to a maximum, and nothing while N is G or less. A step is the `stood_by` row of `data/run/meters.tres` (1 Famine). The grace and the maximum are `seat_grace_sets` (3) and `seat_max_steps` (4) in `data/run/default_run.tres`. The fourth Quota in a row adds 1 Famine, the fifth 2, the sixth 3, and every later one 4.
- The cost is applied at the Quota's end (`core/run/quota_close.gd`), after the missed-target row, starvation, re-education and the record of styles and risen villagers, and before Resentment is counted. It goes through the same meter path as every other source (`RunMeters.apply_amount`), so a Cadre, Reform or debuff that changes Famine changes it too. Starvation was already checked, so this Famine can starve a family only at a later Quota's end. A run it takes to the death threshold ends as a Famine death.
- The count is saved with the run. `RunRecord.migrate_from_13` starts an older save's count at zero, and a count that is missing, negative or not whole marks the save damaged.
- The loop logs a `STOOD_BY` event on the last free Quota (value 0) and on every Quota that pays (value the steps, amount the Famine added), so the presentation never works the rule out. The Quota summary names the cost when paid and warns on the last free Quota, except the run's last Quota. The Famine keyword's text lists the source with its numbers, written by hand, so it must change with the data.

## Consequences

- The bid is a choice with a cost on both sides: taking a held seat adds Resentment, and leaving it adds Famine.
- A run played without ever bidding is very hard to survive. The collective ending stays reachable for a player who takes the seat as often as the grace asks.
- Mixed and private also pay it when the cards or a risen villager keep them out of the seat for several Quotas.
- The tutorial and the demo are short enough that the grace covers them. The demo has three Quotas, so its third can reach the grace but not pass it.
- With these numbers and the others tuned around them, the harness's ordering held past its 90% intervals on 61 seeds.
- Rejected: 3 Famine whenever one villager kept the seat through a whole Quota. It fired on more than a third of mixed's and private's Quotas as well as collective's, and hurt mixed more than collective. A cost that grows with the run of Quotas separates a player who never bids from one who bids now and then.
