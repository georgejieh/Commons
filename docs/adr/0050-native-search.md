# ADR 0050: Villagers choose their plays from a ranking made by a native library

- Status: Accepted (2026-12-13). Proposed 2026-12-12 as a measured prototype. Supersedes the search, the deadline and the worker pool of [ADR 0030](0030-searched-decisions.md), and the parts of [ADR 0009](0009-bots-and-the-core-boundary.md), [ADR 0011](0011-tier-strength-bar.md) and [ADR 0037](0037-stability.md) that describe them.

## Context

The Expert tier decided by search: it dealt the unseen cards up to 48 times and played each deal out for up to three candidate plays, with the Medium policy at every seat ([ADR 0030](0030-searched-decisions.md)). In GDScript one full search took about a second on one thread of the development PC, against a deadline of 300 ms. The game therefore spread samples over worker threads, stopped at the deadline, and decided on the samples that finished. Three costs followed:

- How well Expert played depended on the player's processor. A decision that finished fewer than 12 samples kept the unsearched play.
- A decision depended on the clock, so every searched decision was written to the run record for replay.
- The tools that play many games (balance, soak, tournament) spent most of their time in rollouts, and the nightly balance run lowered Expert to 12 samples to fit its time limit.

No other part of the game that was measured is slow: classification, move generation and the other tiers' decisions take microseconds to a few milliseconds ([docs/perf.md](../perf.md)).

The villagers were also meant to differ in how they play, not only in how well. Their one trait for hand types, a bonus the scorer added to a play's score, hardly changed what they played (see the measurements).

## Decision

A Rust library ranks a villager's plays by rollouts, and the villager chooses from the ranking by its traits. The rules, the legality checks and the tiers' policies stay in GDScript, which remains the reference.

The library:

- `native/search` is Rust with no engine dependency. It holds what a rollout reaches (patterns, the comparator, lean move generation, rule sets, wild ranks, the per-seat tables, the hand decomposer and the Medium lead and follow policy), the dealing of the unseen cards, and the ranking.
- `native/search_gd` exposes it to GDScript as the class `NativeSearch` with the `godot` crate (gdext 0.5.6, API level 4.7). A decision crosses as packed arrays in one call.
- A ranking gives each play a few deals, drops the lower half by wins and gives the plays left twice the deals, until a budget of rollouts is spent. The tier's policy play is never dropped. Plays that differ only in their kickers are ranked as one.
- Deals are uniform over the unseen cards, or inferred: several candidate deals are drawn for each one kept, the round so far is replayed on each, a deal loses weight for every past decision of another seat that the Medium policy would have made differently, and deals are kept in proportion to their weights. A limit on the deals kept bounds the time.
- For a peasant, the ranking also counts the deals on which a play leaves its side room: the landlord cannot beat the standing play without a bomb or the rocket, and the partner owns it or can beat it the same way.
- A ranking can run on a thread the library owns, which never calls into the engine, so the game's frame does not wait for it.

The choice:

- Every villager that is not scripted and is not slacking ranks its plays. A play's worth is its win estimate, plus the villager's liking for its hand type, plus, for a peasant, a room weight times the play's room. The villager takes the play of highest worth, its tier's policy play on a tie. A play that empties the hand is taken without a ranking.
- Expert ranks on inferred deals (4 drawn for each kept, doubt and partial 0.1, 150 kept) and counts a play above its policy play when it wins more of the same deals by a margin of 0.125. Easy, Medium and Hard rank on uniform deals, and a play's estimate never counts for more than their policy play's. They leave their own play only for a type they like or for room, so the tiers keep their strength order.
- A family likes some hand types at one of three levels, worth 0.1, 0.2 or 0.3 of win estimate. A liking can take a play the policy's gates hold back, such as a bomb the policy would save. It never counts for a bomb on the partner's play. A villager that copies the player takes its likings from the hand types the player has played, 0.3 for the most played and the rest in proportion.
- The room weight comes from the cooperation trait (0, 0.05 or 0.1) and rises with loyalty. A grudge against the partner turns it toward a negative weight of 0.2, so a villager with a grudge takes plays its partner cannot follow.
- A ranking is skipped when it could not change the play: the tier is not Expert, the room weight is 0 and no ranked play is of a type liked more than the policy play's.
- The numbers are in `BotWeights` and `PersonalityTable`. The budget is 1,000 rollouts, 4 deals in the first round and 2 plays kept.

Where it runs:

- `core/bots` holds the ranking's data and arithmetic (`PlayRanking`, `PlayChoice`) and never calls the library. `game/bots` makes the call (`PlayRanker`), finding the class by name so that every script loads without it.
- The run loop stands still for each such villager, as it does for the player. In the game the controller starts the ranking on the library's thread and polls it each frame. Tools and tests rank blocking on the calling thread, with the same result.
- Every such villager's play is written to the run record and a resume replays it without ranking again, so a resume does not depend on the library's build or platform.
- Without the library the game logs one error that names the build command, and villagers play their tiers' policy plays.
- The library is built from source by `bash tools/build_native.sh` into a folder git ignores. CI builds it before the tests and the exports, and each package carries it beside the game's binary.
- The Linux library that ships is linked against glibc 2.28, from 2018, because the engine asks for a Linux distribution released after 2018; built plainly in the CI container it needed 2.34.
- The game is built for Windows and Linux on x86_64. There is no macOS build: no Mac is at hand to test one on, and an untested build would be a claim nobody has checked.

Removed: the GDScript search with its candidates, samples, deadline and grace period, the worker-pool runner, the tool that measured Expert at its deadline, the scorer's bonus per hand type, and the option that lowered Expert's samples in the balance and soak runs. `SearchReference` keeps the GDScript rollout and uniform deal, which the library is checked against.

Tried in the prototype and not adopted, with their measurements below: more samples for the old search, aiming for a lower place in the ranking, and telling the search an opponent's habit.

## Measurements

The matches below were played with the prototype on 2026-12-12 and 2026-12-13. They name some things that were not adopted: `type_bias` is the scorer's bonus per hand type, a lead habit is a model of what a seat likes to lead, and cooperation is the room weight.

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

### The game's settings

GitHub-hosted Linux runners, one thread a match, 2026-12-13, played through the game's own ranking and choice after adoption: 1,000 seeded deals, 2,000 games a row, against Hard unless a row says otherwise. The standard error of a win rate is 0.8 to 0.9 points. Each match that ranked a play compared the first round of its first rankings with GDScript, 20 rankings for an Expert with no traits and 5 for a family, and found no difference. No match saw an illegal play or a ranking refused.

An Expert with no traits. Time is the mean for one decision, with encoding; the rows ran on different runners, so the times compare only roughly:

| Ranking | Side B | Win rate | Mean |
| --- | --- | --- | --- |
| The game's: budget 1,000, 4 deals drawn for each kept, 150 kept | Hard | 59.5% | 19 ms |
| The same | Medium | 72.3% | 24 ms |
| Uniform deals | Hard | 57.4% | 23 ms |
| No limit on the deals kept | Hard | 61.6% | 45 ms |
| 100 kept | Hard | 58.8% | 15 ms |
| Budget 500 | Hard | 59.4% | 18 ms |
| The game's, one wild rank | Hard | 60.3% | 43 ms |
| The game's, one wild rank and big bombs | Hard | 60.4% | 56 ms |

A config of each tier with no traits, and each family's own config with no drift. A family differs from its tier by its other traits too, so the difference is not the cost of its liking alone. Leads of a liked type are counted among the leads where one was offered; room is the share of ranked peasant decisions whose play left room on the true hands; the times are the ranking call:

| Villager | Tier | Likes | Liking | Room weight | Win rate | Leads of a liked type | Room | Mean | 95th percentile | Slowest |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| No traits | Easy | | | | 27.7% | | | not ranked | | |
| Chen | Easy | bombs | 0.3 | 0 | 22.5% | 75% | 0% | 86 ms | 148 ms | 242 ms |
| Gao | Easy | pairs | 0.2 | 0 | 24.2% | 75% | 7% | 53 ms | 138 ms | 282 ms |
| Liu | Easy | pairs | 0.3 | 0 | 23.6% | 84% | 7% | 58 ms | 148 ms | 291 ms |
| Xu | Easy | trios | 0.1 | 0.1 | 33.1% | 69% | 19% | 30 ms | 91 ms | 232 ms |
| No traits | Medium | | | | 43.6% | | | not ranked | | |
| Li | Medium | trios | 0.3 | 0.05 | 40.6% | 87% | 21% | 26 ms | 82 ms | 224 ms |
| Qin | Medium | chains | 0.2 | 0.05 | 44.9% | 86% | 21% | 23 ms | 77 ms | 247 ms |
| Sun | Medium | chains | 0.3 | 0.1 | 44.0% | 93% | 22% | 23 ms | 77 ms | 241 ms |
| Wang | Medium | pairs | 0.1 | 0.1 | 43.5% | 59% | 21% | 21 ms | 67 ms | 405 ms |
| No traits | Hard | | | | 50.0% | | | not ranked | | |
| Deng | Hard | | | 0 | 49.4% | | | not ranked | | |
| Feng | Hard | chains | 0.1 | 0.1 | 49.2% | 66% | 23% | 31 ms | 100 ms | 310 ms |
| Zhao | Hard | bombs | 0.2 | 0.05 | 47.4% | 52% | 20% | 24 ms | 71 ms | 218 ms |
| Zhou | Hard | trios | 0.2 | 0.05 | 46.7% | 76% | 20% | 33 ms | 100 ms | 284 ms |
| No traits | Expert | | | | 59.5% | | 16% | 31 ms | 78 ms | 233 ms |
| Ma | Expert | | | 0.05 | 59.2% | | 21% | 28 ms | 71 ms | 227 ms |
| Tang | Expert | chains | 0.2 | 0 | 57.9% | 78% | 14% | 27 ms | 71 ms | 216 ms |

Trios are a trio alone or with a single or a pair; chains are straights, pair chains and airplanes; bombs include the rocket. The two youths were not played.

## Consequences

- An Expert decision no longer depends on the player's processor finishing in time. On a GitHub runner an Expert's ranking took 31 ms on average and 233 ms at its slowest; a family's took 21 to 86 ms on average and 216 to 405 ms at its slowest. The ranking runs on the library's thread, so a slow one delays that villager's play and not the frame. No minimum-spec machine was measured.
- Expert is stronger. Against Hard the old search with every sample finished won 53.5%, and the adopted ranking won 59.5%, and 60.3% with a wild rank.
- A villager's style costs little strength, and the tiers keep their order. Against Hard the families won 22.5% to 33.1% at Easy, 40.6% to 44.9% at Medium, 46.7% to 49.4% at Hard and 57.9% to 59.2% at Expert, where the tiers with no traits won 27.7%, 43.6%, 50.0% and 59.5%. The largest loss was 5.2 points, for an Easy villager that likes bombs by 0.3; an Easy villager with a room weight gained 5.4. A villager with a liking led a liked type in 52% to 93% of the leads that offered one.
- Cooperation changes how a peasant plays without making its side win more: at a weight of 0.1 the plays that leave room rose from 15.5% to 23% and the side's win rate fell by 1.5 points. A spite of 0.2 in one peasant cost its side 8 points.
- Every villager's decision now takes a ranking, where only Expert's took a search. The loop waits for each.
- More plays are written to the run record: every unscripted villager's, not only Expert's. A save made before this change holds fewer decisions than a replay asks for, so it resumes at its last checkpoint, as a save whose content changed does ([ADR 0033](0033-saves-across-content-changes.md)).
- The Medium policy and the rules a rollout reaches exist twice. A change to either must be made in both, and CI records rollouts from GDScript and replays them in the library on every run to catch a difference.
- Anyone who runs the game from source needs a Rust toolchain (1.100.1) to build the library, or the villagers play without styles. A change to the searched policy needs it too.
- `core/` stays GDScript with no engine dependency; the library has none either.
- macOS players get no build. Adding one needs a Mac to build, sign and test on.
- gdext is at version 0.5 and announces occasional breaking changes. The library is called from the engine's main thread only; a tool that plays on worker threads hands its rankings to the main thread.

Still open:

- A decision that starts with a bomb in the trick has no recorded rollout.
- Dealing by the plays so far when a hand is exposed was not measured for strength, and the families were not played with wild ranks.
- The two youths and a villager that copies the player were not played.
- The families were measured with no drift: what famine, denunciation, loyalty and a grudge do to a villager's win rate was not measured.
- Dealing by the plays so far replays the round from its first lead on each candidate deal, at every decision. Keeping deals between a seat's decisions is not built.
- The room a play leaves is not what makes a side win. A cooperation that helps the side, by feeding the partner a lead it can finish on, is not built.
