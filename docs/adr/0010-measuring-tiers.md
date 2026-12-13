# ADR 0010: What "tier A beats tier B" means

- Status: Accepted (2026-11-01)

## Context

Each bot tier is meant to beat the tier below it by a set margin over thousands of seeded games. A single game cannot show that, because the landlord side has a built-in edge and deals swing results.

## Decision

Play each seeded deal twice with a fixed landlord in seat 0: A as landlord against two Bs, then B as landlord against two As. A's win rate is taken across both games, and bidding is left out. `SelfPlay.play_duplicate()` does this, so 2,000 games means 1,000 deals. DouZero's paper ([arXiv 2106.06135](https://arxiv.org/abs/2106.06135), section 5.1) uses the same method: it plays each deck twice with the sides switched.

Full games with bidding are reported separately by `tools/tournament.gd`.

## Consequences

- Deal luck cancels within each pair, so fewer games give a usable margin.
- A tier's strength as landlord and as peasant both count, and the harness reports them apart.
- A 60% bar is demanding: in the DouZero paper's Table 1, DouZero wins 58.6% against DeltaDou, the second-ranked program it tested.
- Rejected: seating one A with two Bs at random, which is noisy and often puts A on a side with B, and letting bidding pick the sides, which mostly measures the deal because the tiers bid alike.
