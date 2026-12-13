# ADR 0011: Strength bars for Hard and Expert

- Status: Accepted (2026-11-01). Revised 2026-12-13: the Expert search, its deadline and the commands that measured them are superseded by [ADR 0050](0050-native-search.md); the time budgets of Easy, Medium and Hard still hold.

## Context

The first target was for each bot tier to beat the tier below it at least 60% of the time, measured as in [ADR 0010](0010-measuring-tiers.md), with time budgets of a median under 30 ms and p99 under 100 ms for Easy to Hard, and a p99 under 400 ms on worker threads for Expert. Each measurement below is 2,000 games over 1,000 deals, a margin of about 2.2 points at 95%.

| Pair | Win rate | Target |
| --- | --- | --- |
| Medium over Easy | 63.3% | 60%, met |
| Hard over Medium, with an endgame search | 57.1% | 60%, missed |
| Expert over Hard | 50.1% | 60%, missed |

Hard's time budget left no room for more samples in its search, and several extra heuristics for Hard each failed to help. Expert's rollouts use the Medium policy, so Hard's search looked like it was taking Expert's advantage.

## Decision

- **Hard** plays by rules alone, with no search. Its bar is 55% over Medium (measured 56.4%). Tiers should feel different to play against, and only Expert searches.
- **Expert** searches 3 candidates over 48 deals of the unseen cards, playing each out with the Medium policy. It keeps the policy's play unless another candidate leads by 12.5% of the finished samples. At the deadline it uses the samples that finished, at least 12, and otherwise falls back to Hard. Expert's bar is no weaker than Hard: at least 50% over Hard in 2,000 games.
- The numbers (`expert_candidates`, `expert_samples`, `expert_margin`, `expert_min_samples`, `expert_deadline_usec`, `expert_grace_usec`) are in `data/bots/default_weights.tres`. The live deadline is 300 ms.

## Consequences

- Expert wins 53.0% over Hard through `ExpertRunner` at the live deadline (2,000 games, margin 2.2, 0 illegal actions), so the bar is met. Its p99 is 357 ms, which leaves about 43 ms of headroom under 400 ms. A slower machine may miss that. The step up from Hard is small and players may not feel it.
- The nightly job does not measure Expert. After changing Expert, run `tools/expert_deadline.gd` (`-- --deals 1000 --seed 0`) by hand. The tournament gives Expert unlimited time and cannot measure what players get.
- Removing Hard's search cost it 0.7 points against Medium and gave Expert nothing. Hard's search was not what held Expert back.
- Sample noise held Expert back. With 12 samples it overturned its policy's play in 31% of decisions, mostly on chance differences. More samples and a required lead fixed that.
- Rolling out with the Hard policy gave the same strength as the Medium policy at a higher cost per rollout.
- Expert given the true hands wins about 62% over Hard, so about 9 points are held in the hidden cards. Two ways of inferring them from play history did not beat an even deal of the hidden cards by more than their margin: weighting by passes, and keeping the deals that best explain the last 8 or 16 moves. An exact endgame solver over every split of the hidden cards also gave no gain, and its slowest decisions took from 16 s to 535 s.
- Letting Expert see some hidden cards is the one tested route to more strength. It trades fairness for strength, so it would have to be shown to the player, for example as a villager trait or modifier.
- Rejected: lowering Hard's bar to its old measured value while keeping its search, which makes Expert a Hard with a longer think, and raising the time budgets, which makes the player wait on every bot turn.
