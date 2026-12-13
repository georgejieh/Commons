# ADR 0013: How a debuff ladder spends its severity budget

- Status: Accepted (2026-11-04)

## Context

A Set's debuff ladder gives one debuff to each round after the first, under these rules:

- A tier cap: a round's tier never exceeds its round number.
- Tier weights of 60, 30 and 10.
- No repeated debuff, and one debuff per lever.
- A severity budget per Set (small 5, large 6, boss 8). A draw that would exceed it is redrawn one tier lower.

The rules can conflict. In a small Set, rounds 2 and 3 drawing tiers 2 and 3 spend the whole budget of 5, so round 4 cannot draw anything. The lever rule adds a second conflict: the only tier-1 debuffs pull the scoring and economy levers, so a late round can find nothing legal at any tier it can afford.

## Decision

`DebuffLadder.draw()` reserves one budget point for each round still to draw. A round's tier is capped at the remaining budget minus that reserve, so every round can still afford tier 1. A round goes clean only when the lever rule leaves nothing to pick. Weights and budgets are in `data/run/default_ladder.tres`.

Over 100,000 ladders drawn from the debuff pool, the last round was clean in 5.4% of small and 2.6% of large Sets, and never in boss Sets. The cost is that the weights bend in small Sets: round 3 is tier 3 in about 20% of ladders, not 60%, and round 4 is mostly tier 1. `tools/ladder_report.gd` reports the current shares.

## Consequences

- Every hard rule (cap, no repeats, levers, budget) holds, and the ladder comes closest to one debuff per round.
- Tuning the budgets or the tier-1 pool changes how often small Sets reach tiers 3 and 4.
- Rejected: spending greedily, which leaves later rounds clean once the budget is spent, so most small Sets break "one debuff each round", and raising the budgets or adding tier-1 debuffs on other levers instead, which changes content rather than the draw.
