# ADR 0050: The Expert search can run in a native library

- Status: Proposed (2026-12-12, measurements added 2026-12-13). A measured prototype exists; the game does not use it.

## Context

The Expert tier decides by search: it deals the unseen cards up to 48 times and plays each deal out for up to three candidate plays, with the Medium policy at every seat ([ADR 0030](0030-searched-decisions.md)). In GDScript one full search takes about a second on one thread of the development PC, against a deadline of 300 ms. The game therefore spreads samples over worker threads, stops at the deadline, and decides on the samples that finished. Three costs follow:

- How well Expert plays depends on the player's processor. A decision that finishes fewer than 12 samples keeps the unsearched play.
- A decision depends on the clock, so every searched decision is written to the run record for replay.
- The tools that play many games (balance, soak, tournament) spend most of their time in rollouts, and the nightly balance run lowers Expert to 12 samples to fit its time limit.

No other part of the game that was measured is slow: classification, move generation and the other tiers' decisions take microseconds to a few milliseconds ([docs/perf.md](../perf.md)).

## Decision

Proposed: keep the rules and the policy in GDScript as the reference, and run the rollouts of a search in a Rust library called once per decision.

The prototype in `native/` does this without changing the game:

- `native/search` is a Rust library with no engine dependency. It holds the parts a rollout reaches: patterns, the comparator, lean move generation, rule sets, wild ranks, the per-seat tables, the hand decomposer with its memo, and the Medium lead and follow policy. Its entry point, `roll_many`, takes one position, the sampled deals and the candidate plays, and returns a win or a loss for each pair.
- `native/search_gd` wraps `roll_many` as a GDExtension class with the `godot` crate (gdext 0.5.6, API level 4.7). Inputs and results cross as packed arrays, so a decision is one call.
- Choosing the candidates, dealing the unseen cards and picking the best play stay in GDScript. Weights and rules are read from the loaded Resources and passed in.
- `tools/search_fixtures.gd` plays seeded deals and records every rollout of every searched decision: its inputs, its winner and each move. The library's tests replay the records and compare move by move.
- `tools/native_search_bench.gd` loads the extension by path, runs the same decisions through `ExpertSearch.roll` and through the extension, checks the results match and times both.

The prototype also tries what the time saved can buy:

- `rank` deals the unseen cards from the game's seeds and ranks the legal plays, not three candidates. Plays that differ only in their kickers count as one, and the best of them by the policy's score stands for the group. Each play gets a few deals, the lower half by wins is dropped, and the plays left get twice the deals, until a budget of rollouts is spent. The policy's play is never dropped, and `tools/search_ranking.gd` puts another play ahead of it only when that play beats it by the Expert's margin.
- `rank_inferred` deals by how well a deal explains the plays made so far. It draws several times the deals it needs, replays the round on each, lowers a deal's weight for every past decision of another seat that the rollout policy would have made differently there, and keeps deals in proportion to their weights, so a likely deal can be kept more than once. `doubt` is the weight a deal keeps when the policy would have passed and the seat played, or the reverse; `partial` is the weight when both played but not the same cards. The model of every other seat is the rollout policy, Medium, whoever sits there.
- `SearchStyle` in `tools/` chooses from a ranking as a villager with traits would: it adds a liking for some hand types to each play's win estimate, and may aim for a lower place among the plays whose estimates are within a band of the best; with no other play in the band it takes the first. A play that empties the hand is always taken.
- A ranking rolls a play out at most once on each distinct deal. Within a decision a rollout is decided by its deal and its first play, so when the resampling repeats a deal the earlier result is counted again.
- When deals are inferred, `pool` limits the deals kept for a decision, and with them the deals replayed against the plays so far and the deals any play is given.
- For a peasant, each play's tally counts the deals on which the play leaves its side room: the landlord neither owns the trick nor holds a play that beats it without a bomb or the rocket, and the partner owns the trick or holds such a play. For a pass the trick is the play on the table. `SearchStyle` has a cooperation that adds that share to a play's worth; a negative cooperation is spite.
- A decision can give each seat a bonus per hand type, which the rollouts and the replay add where the game's scorer adds a villager's `type_bias`, so the search can model a seat that favours some hand types.
- A seat can have a lead habit, a liking per hand type. When it leads and none of going out, a forced win or feeding its partner decides the lead, it leads the weakest of its groups of the type it likes best: the groups are those of the hand's split into plays with the 2s, jokers and bombs left out, and the weakest has the most cards below 10. Rollouts and the replay each take their own habits, and the extension returns the policy's play for one seat, so a match can seat a Medium with a habit.
- `tools/search_strength.gd` and `tools/search_styles.gd` play seeded matches through the extension and report the win rate, the time per decision and what each villager plays.

### Speed

Development PC (Intel Core i7-6700K, Windows 10), one thread, 2026-12-12.

| Check | Result |
| --- | --- |
| Recorded rollouts replayed in Rust, compared move by move | 29,712 rollouts, 547,997 moves, 0 differences |
| In engine, on a seed the records do not hold, results compared | 165 decisions, 22,560 rollouts, 0 differences |
| GDScript, one rollout | 8.3 to 10.0 ms |
| Extension, one rollout, with encoding and the call | 67 to 69 µs |
| GDScript, a decision of 48 deals by 3 candidates | 1.2 to 1.4 s |
| Extension, the same decision | 9.7 to 9.9 ms |
| Speed-up through the extension | 120 to 150 times |
| Encoding, per decision | about 0.2 ms |

The records cover plain rules, one and two wild ranks, big bombs, an edited deck, Cadre tables that differ by seat, wild ranks for one seat, and the alternate rule switches, with Expert as landlord and as peasant in each. No recorded decision starts with a bomb already in the trick.

The library is 1.56 MB on Windows and builds in about a minute from clean with the GNU toolchain. It builds and passes its tests on Linux in CI. A macOS build was not made.

### Strength

GitHub-hosted Linux runners, one thread a match, 2026-12-13. A match plays each seeded deal twice: side A is the landlord in one game and both peasants in the other. Side B is Hard unless a row says otherwise. The standard error of a win rate is 0.5 to 0.7 points over 3,000 games and 0.8 to 1.0 over 2,000. Every match starts from the same seed. No match saw an illegal play. The matches of the first table each played 20 searches in GDScript as well and compared every rollout's result; the later matches each compared the first round of 5 rankings on uniform deals. Neither found a difference. The halving and the inferred deals have no GDScript counterpart to compare with.

More samples for the present search, 3,000 games a row:

| Side A | Win rate |
| --- | --- |
| 48 deals, 3 candidates: the present Expert with every sample finished | 53.5% |
| 96 deals | 54.2% |
| 192 deals | 54.3% |
| 384 deals | 54.0% |
| 768 deals | 54.2% |
| 192 deals, 5 candidates | 54.6% |
| 192 deals, 8 candidates | 54.9% |
| 384 deals, margin 0.06 | 54.1% |
| 384 deals, margin 0 | 53.1% |
| 384 deals, against the 48-deal Expert | 50.6% |
| 768 deals, 5 candidates, against the 48-deal Expert | 51.0% |
| 48 deals, one wild rank | 55.1% |
| 192 deals, one wild rank | 55.8% |

Ranking the legal plays on uniform deals, 2,000 games a row. Time is the ranking of one decision, which is the native call and reading its results:

| Budget in rollouts | Side B | Win rate | Mean | 95th percentile |
| --- | --- | --- | --- | --- |
| 500 | Hard | 57.5% | 19 ms | 52 ms |
| 1,000 | Hard | 57.4% | 36 ms | 98 ms |
| 2,000 | Hard | 57.6% | 77 ms | 202 ms |
| 4,000 | Hard | 57.4% | 119 ms | 314 ms |
| 1,000 | 48-deal Expert | 54.5% | 37 ms | 102 ms |
| 4,000 | 48-deal Expert | 55.3% | 151 ms | 399 ms |

The play ranked first is the Expert's play in 89% of ranked decisions.

Choosing from the ranking by traits, budget 1,000, 2,000 games a row against Hard. A liking adds 0.3 to the win estimate of the liked types. The band is how far below the best estimate a play may be for a lower place to reach it:

| Villager | Win rate | Leads of a liked type, when one was offered |
| --- | --- | --- |
| Takes the first place | 57.4% | |
| Likes straights, pair chains and airplanes | 54.8% | 89% |
| Likes bombs and the rocket | 53.3% | 45% |
| Likes trios | 51.1% | 81% |
| Likes pairs | 43.5% | 73% |
| Aims below the first place 3 times in 10, band 0.2 | 38.9% | |
| Aims for the second place, band 0.1 | 31.6% | |
| Aims for the third place, band 0.1 | 22.2% | |
| Aims below the first place 5 times in 10, band 0.3 | 21.9% | |

The villager who aims for the second place still took the first in 29% of its ranked decisions, having no other play in its band.

Dealing by the plays made so far, budget 1,000, 2,000 games a row, with `partial` equal to `doubt`. Times are from the matches against Hard:

| Deals drawn for each deal kept | Doubt | Against Hard | Against Medium | Mean | 95th percentile |
| --- | --- | --- | --- | --- | --- |
| Uniform deals | | 57.4% | 65.6% | 37 ms | 99 ms |
| 4 | 0.3 | 60.3% | 71.9% | 89 ms | 179 ms |
| 4 | 0.1 | 61.6% | 74.5% | 89 ms | 179 ms |
| 8 | 0.03 | 60.6% | 74.6% | 202 ms | 429 ms |

Against Medium the same settings took 109 to 189 ms on average. The slowest single decision of a match took 0.7 to 1.1 s with 4 deals drawn for each kept and 1.3 to 1.4 s with 8. With 4 drawn and doubt 0.1 against Hard, 43% of the deals kept were distinct.

How far the deals are from the true hands, against Hard, with 4 deals drawn and doubt 0.1. The distance compares how many cards of each rank a deal gives a hidden hand with what that hand holds: half the sum of the differences, as a share of the hand's size, so 0 is the same ranks and 1 is no card in common. It is averaged over a decision's deals:

| Cards played | A peasant's deals of its partner, uniform | Inferred | The landlord's deals of a peasant, uniform | Inferred |
| --- | --- | --- | --- | --- |
| 0 to 9 | 0.31 | 0.29 | 0.33 | 0.32 |
| 10 to 19 | 0.32 | 0.26 | 0.36 | 0.34 |
| 20 to 29 | 0.34 | 0.20 | 0.39 | 0.33 |
| 30 or more | 0.37 | 0.11 | 0.43 | 0.29 |

Limiting the deals kept, 2,000 games a row against Hard with 4 deals drawn for each kept and doubt 0.1, after repeated deals stopped being rolled out again. Deals tested are the distinct candidate deals replayed for one ranked decision, and the times are the ranking call. The rows ran on different runners, so the times compare only roughly:

| Deals | Win rate | Deals tested | Rollouts played | Mean | 95th percentile | Slowest |
| --- | --- | --- | --- | --- | --- | --- |
| Uniform | 57.4% | 0 | 751 | 21 ms | 65 ms | 274 ms |
| Inferred, no limit | 61.6% | 1,135 | 440 | 82 ms | 197 ms | 596 ms |
| Inferred, 150 kept | 59.5% | 415 | 200 | 28 ms | 72 ms | 208 ms |
| Inferred, 100 kept | 58.8% | 288 | 162 | 28 ms | 77 ms | 276 ms |
| Inferred, 50 kept | 57.9% | 154 | 120 | 11 ms | 36 ms | 186 ms |
| Inferred, 50 kept of 8 drawn each | 58.7% | 288 | 127 | 17 ms | 49 ms | 188 ms |
| Inferred, no limit, budget 500 | 58.7% | 602 | 236 | 38 ms | 90 ms | 294 ms |

Against Medium, 100 kept won 71.8%, between the uniform deals' 65.6% and 74.5% with no limit.

Cooperation and spite, 2,000 games a row against Hard on inferred deals with 100 kept. Room is the share of the villager's ranked peasant decisions whose chosen play left room on the true hands. Each win rate is over 1,000 games, a standard error of about 1.5 points:

| Villager | Win rate as peasants | Room |
| --- | --- | --- |
| No cooperation | 62.2% | 15.5% |
| Cooperation 0.1 | 60.7% | 23.0% |
| Cooperation 0.2 | 60.0% | 23.2% |
| Cooperation 0.4 | 55.1% | 24.4% |
| Cooperation 0.2, the partner without | 59.2% | 21.0% |
| Cooperation 0.2 on uniform deals | 56.0% | 22.8% |
| Spite 0.2 | 45.4% | 5.7% |
| Spite 0.2, the partner without | 53.9% | 7.7% |

On uniform deals a peasant side without cooperation won 60.0% with a room of 15.4%.

Weaker traits, 2,000 games a row against Hard on uniform deals, where taking the first place wins 57.4%:

| Villager | Win rate | Leads of a liked type, when one was offered |
| --- | --- | --- |
| Likes trios by 0.1 | 54.8% | 55% |
| Likes trios by 0.2 | 53.4% | 70% |
| Likes pairs by 0.1 | 52.9% | 49% |
| Likes pairs by 0.2 | 47.6% | 62% |
| Aims for the second place, band 0.03 | 49.4% | |
| Aims for the second place, band 0.05 | 44.1% | |
| Aims below the first place 3 times in 10, band 0.05 | 49.4% | |

An opponent with a habit, 2,000 games a row on inferred deals with 100 kept. Side B is Medium with a `type_bias` for pairs; 2.0 is the most the game gives a villager that copies the player. The model is whether side A's ranking gives B's seats that bias. The share of pairs is from the match without a model, and for no bias from the match with one:

| B's bias for pairs | Pairs among B's plays | A, no model | A, model in rollouts | A, model in rollouts and replay |
| --- | --- | --- | --- | --- |
| 0 | 30.8% | 71.8% | | 71.6% with a bias of 2.0 modelled |
| 2.0 | 31.3% | 71.5% | 71.5% | 71.8% |
| 8.0 | 32.5% | 71.7% | 72.5% | 72.1% |

Against Hard with a bias of 8.0, A won 58.3% with no model and 58.6% with the model in both.

An opponent with a lead habit, 2,000 games a row on inferred deals with no limit on the deals kept. Side B is Medium with a lead habit, or a villager that likes pairs, or straights, pair chains and airplanes, by 0.3 and chooses from its own ranking on uniform deals. The model is whether side A's ranking gives B's seats the habit; for a villager it is a Medium with that lead habit, which is not how the villager chooses. The share of leads is from the match without a model, and for no habit from the match that models one for pairs. The distance is from A's deals to the hands of its opponents, without a model and with the model in both:

| Side B | Leads of the liked type, when B could | A, no model | A, model in rollouts | A, model in rollouts and replay | Distance |
| --- | --- | --- | --- | --- | --- |
| Medium, no habit | 34.8% for pairs | 74.5% | | 71.8% with a pairs habit modelled | 0.272, 0.302 |
| Medium that leads pairs | 58.2% | 74.9% | 73.9% | 75.8% | 0.277, 0.262 |
| Medium that leads chains | 85.7% | 73.3% | 73.3% | 73.5% | 0.293, 0.286 |
| Villager that likes pairs | 72.4% | 68.3% | | 67.7% | 0.306, 0.302 |
| Villager that likes chains | 88.2% | 57.5% | | 57.1% | 0.331, 0.330 |

## Consequences

If adopted:

- A full search took about 10 ms on one thread of the development PC, 30 times under the deadline, so a decision should finish all its samples on a much slower processor, and the worker pool, the deadline and the grace period would no longer be needed for strength. No minimum-spec machine was measured.
- More samples did little for the present search: from 48 deals to 768 the win rate moved by 0.7 points, about one standard error. Ranking the legal plays gained about 4 points against Hard and won 54.5% against the 48-deal Expert, and dealing by the plays so far gained about 4 points more against Hard and 9 against Medium. Budgets of 500 and 4,000 rollouts ranked within 0.2 points of each other.
- A villager can choose from the ranking by traits at the cost of one sort. What a trait costs in strength is measured: a liking of 0.3 for a hand type cost 3 to 14 points, and aiming for the second place within a band of 0.1 cost 26.
- Dealing by the plays so far took 2.4 to 3.5 times as long as uniform deals at 4 deals drawn for each kept, and its slowest decisions pass the Expert's 300 ms. Limiting the deals kept brings the time to that of uniform deals and gives up strength with it: against Hard at a budget of 1,000 the win rate rose with the number of deals tested against the plays so far, from 57.9% at about 150 to 61.6% at about 1,100. In these matches the limit traded strength for time.
- Cooperation changed how a peasant plays and did not make its side win more in these matches: plays that leave room went from 15.5% to 23%, and the side's win rate fell by 1.5 points at 0.1, 2.2 at 0.2 and 7 at 0.4. On uniform deals a cooperation of 0.2 cost 4 points. Spite of 0.2 cost the side 8 points in one peasant and 17 in both. Cooperation acts on the choice from the ranking, not on which plays the ranking keeps.
- The game's `type_bias` hardly changed what Medium played: its usual lead, the weakest group, is chosen without the score the bias is added to. A bias of 2.0 for pairs raised Medium's share of pairs by half a point, and modelling it in the search moved no win rate by more than one standard error. A villager's style shows in the choice from a ranking: with a liking of 0.1 a villager led a liked type about half the times it could, and with 0.3 four times in five for trios and nine in ten for chains.
- Telling the search an opponent's lead habit moved its win rate by no more than about one standard error of a win rate, in either direction. Against a Medium that led pairs 58% of the times it could, where a plain Medium led them 35%, the model changed the win rate by -1.0 points in the rollouts and by +0.9 in the rollouts and the replay; against chains by 0.0 and +0.2; against the two villagers by -0.6 and -0.4. With the habit in both, the deals were slightly closer to the true hands. Modelling a pairs habit that Medium did not have lowered the win rate by 2.8 points and left the deals further from the true hands. Against Medium without a model, A won 74.5% with no habit, 74.9% against the pairs habit and 73.3% against the chains habit, so these matches show no cost of the habit to Medium.
- `core/` stops being GDScript only. The rule that `core/` is pure logic with no engine dependency still holds for the library, which has none.
- The policy exists twice. Every change to a rule or to the Medium policy must be made in both, and the recorded-rollout test must run in CI to catch a difference. GDScript stays the reference: the game's own rules, legality checks and the other tiers do not use the library.
- Releases build the library for Windows, Linux and macOS in CI and ship it with the game; the macOS library is signed before the app that bundles it. The pack check and the export presets need entries for it.
- Anyone changing the searched policy needs a Rust toolchain as well as Godot.
- gdext is at version 0.5 and announces occasional breaking changes. Its support for calls from several engine threads is marked experimental, so the extension is called from one thread.

Open before adoption:

- Whether a search that always finishes can replace the written record of searched decisions. That needs the same result on every platform, so the scoring arithmetic must be checked for operations whose results differ between platforms.
- A decision that starts with a bomb in the trick has no record yet.
- The matches told the search its opponent's habit. The game counts the hand types the player plays; turning a seat's plays into a lead habit is not built, and habits other than the type a seat leads, such as when it passes or spends a bomb, were not modelled.
- Dealing by the plays so far replays the round from its first lead on each distinct candidate deal, at every decision. Keeping the deals from a seat's last decision and replaying only the new plays is not built.
- Ranking with wild ranks, and dealing by the plays so far when a hand is exposed, were not measured.
