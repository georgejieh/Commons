# Native search

A Rust port of the rollout that the Expert bot's search runs, and a GDExtension that exposes it to GDScript. It is a measured prototype: the game does not load it. [ADR 0050](../docs/adr/0050-native-search.md) has the reasons and the measurements.

| Path | Contents |
| --- | --- |
| `search/` | The library, with no engine dependency: patterns, move generation, the Medium policy, the rollout, `roll_many`, dealing the unseen cards, dealing them by what the table has shown, ranking every play by sequential halving, and the room a peasant's play leaves its side |
| `search/tests/replay.rs` | Replays rollouts recorded from GDScript and compares every move |
| `search/tests/rank.rs` | Deals every recorded sample and compares it with the hands GDScript dealt, and checks the ranking against the recorded results |
| `search/tests/infer.rs` | Replays recorded rollouts as rounds played so far, weighs hand-built worlds and checks the resampling |
| `search/tests/cost.rs` | Checks that a ranking on inferred deals with no pool and no cutoff weighs every candidate and rolls out every deal, that a pool bounds the replays and the deals per play, and what a cutoff changes |
| `search/tests/room.rs` | Checks the room test against lean move generation and on hand-built deals |
| `search/tests/habits.rs` | Checks how a decision reads each seat's bonus per play kind, that the recorded rollouts with bonuses differ from plain ones, and that the replay plays by its own table |
| `search/tests/leads.rs` | Checks each seat's lead liking: the lead it changes, the rules that still come first, that a liking at zero or below changes no recorded rollout, that the replay plays by its own table, and how a decision reads four tables |
| `search/examples/bench.rs` | Times the recorded rollouts |
| `search/examples/rank_bench.rs` | Times rankings of the recorded decisions |
| `search_gd/` | The GDExtension class `NativeSearch`, with `roll_many`, `rank`, `rank_inferred`, `deals`, `rooms` and `decide`, built with the `godot` crate, and its `.gdextension` file |

The folder holds a `.gdignore` file, so the editor does not import it, and nothing in the game loads the extension. `tools/native_search_bench.gd` loads it by path.

## Build and test

You need a stable Rust toolchain (built here with 1.100.1) and Godot 4.7.2. Run the Godot commands from the repository root and the cargo commands from `native/`.

```bash
godot --headless --path . --script res://tools/search_fixtures.gd -- --deals 2
```

Plays seeded deals and writes the recorded rollouts, with what each decision's unseen cards are dealt from and the hands dealt, to `native/search/tests/fixtures/` (about 6 MB, not committed). Takes about five minutes. Add `--seed N`, `--variants a,b` or `--out DIR`. The `habits` variant plays the plain deals with rollouts in which each seat adds a bonus of its own per hand type to the plays it scores, as a bot does with `BotConfig.type_bias`, three sets of bonuses in turn.

```bash
cargo test --workspace --release
```

Replays every recorded rollout. It fails with the name of the tool above when no records exist. Set `SEARCH_FIXTURES` to read them from another folder.

```bash
cargo run --release --example bench -- 5
```

Times the recorded rollouts in plain Rust, best of five. `cargo run --release --example rank_bench -- 1000 4 2` times rankings of the recorded decisions with a budget of 1,000 rollouts, 4 deals a play in the first round and 2 plays kept.

```bash
cargo build --release -p search_gd
godot --headless --path . --script res://tools/native_search_bench.gd -- --deals 1
```

Builds the extension, then runs the same decisions through GDScript and through the extension, checks the results match and prints both times. The GDScript side takes several minutes.

```bash
godot --headless --path . --script res://tools/search_strength.gd -- --deals 100 --samples 192
```

Plays seeded deals twice with sides swapped, an Expert with the given search size against Hard, and writes its win rate to `reports/search_strength.csv`. Add `--candidates N`, `--margin F`, `--against medium|expert`, `--wild N`, `--big-bombs`, `--seed S`, `--check N` to compare the first N searched decisions with GDScript, or `--out PATH`. Pushing a `strength/<name>` tag runs a set of search sizes at 1,500 deals each on GitHub Actions.

```bash
godot --headless --path . --script res://tools/search_styles.gd -- --deals 20 --villager all --check 5
```

Plays seeded duplicate deals for each prototype villager against Hard. The villager ranks its plays through `rank`: its own policy's play first, which is never dropped, then one play for each group of plays that differ only in their kickers (the one the policy's scorer rates highest). Another play stands above the policy's only when it wins by the Expert's margin on the same deals. The villager then picks from the ranking by its traits: a liking per hand type and, as a peasant, a cooperation times the play's room added to each play's win estimate, the place it takes in that order, and a chance of taking a lower one, both only among plays whose estimate is within its band of the best. Writes a row per villager to `reports/search_styles.csv` and prints the distance between the villagers' hand-type shares. Add `--villager NAME`, `--partner NAME`, `--band F`, `--liking F`, `--cooperation F`, `--budget N` (rollouts a decision, 1,000 unless set), `--first N` (4), `--keep N` (2), `--margin F` (the stock Expert's unless set; 0 lets any lead outrank the policy's play), `--oversample N`, `--doubt F`, `--partial F`, `--pool N`, `--cutoff F`, `--against medium|hard|expert`, `--wild N`, `--seed S`, `--check N` to compare the first round of N rankings with GDScript, `--extension PATH` or `--out PATH`. Pushing a `styles/<name>` tag runs every villager at 1,000 deals on GitHub Actions, and `best` at other budgets and against Expert.

## Dealing by inference

`rank_inferred` deals `oversample` candidate worlds for each world a ranking plays and weighs each by how well it explains the plays so far. It rebuilds every seat's hand at the first lead (the hand dealt now plus the cards the seat has played) and replays the round. At each past decision of another seat, the rollout policy decides from that hand: a decision it makes as the seat did keeps the weight, a play where the seat played another play multiplies it by `partial`, and a pass where the seat played, or the other way round, by `doubt`. Systematic resampling then draws the worlds the ranking plays, and a shuffle with the same stream orders them. Each candidate costs one replay, about one rollout. A ranking of 1,000 rollouts with 4 deals a play first and 2 plays kept plays about 450 to 500 deals, because the two plays left share the rest of the budget on new deals, so inference adds about `450 * oversample` replays a decision: with `oversample` 4 a decision takes about three times as long. The other seats are modelled as the rollout policy, plain Medium, so a seat that plays otherwise, such as Hard or a person, is explained less well.

A rollout is decided by its deal and its first play, so a ranking rolls each play out once on each distinct deal and counts the result again when the deal comes back; the same holds for a candidate world dealt twice, which is replayed once. `pool` keeps at most that many worlds for a decision, drawn from `oversample * pool` candidates, and no play is given more deals than the pool holds. `cutoff` stops a replay once its weight falls below that share of the best weight found so far for the decision; the world keeps the weight it reached, which is at least its full weight. With `pool` and `cutoff` 0 the ranking is the one every candidate weighed in full gives.

`search_styles.gd` takes `--oversample N` (0 or 1 for none), `--doubt F`, `--partial F` (the doubt unless given), `--pool N` and `--cutoff F`, and writes the distance of the dealt hands from the true ones, uniform and inferred on the same decisions, by stage of the game, to a second CSV named after `--out` with `_hands` added. Its rows count the replays, the past decisions replayed and the rollouts actually played per decision.

## Room for the partner

For each ranked play of a peasant, the ranking counts the deals on which the play leaves room for its side: the landlord holds no play that beats the standing play without a bomb or the rocket, and the partner owns the standing play or holds one that beats it the same way. The standing play is the play, or for a pass the play on the table and its owner, so a pass on the landlord's play never has room. The landlord's rankings count none. The test reads per-rank counts, one pass over the ranks for each shape, and answers as lean move generation does; with wild ranks it lets wild cards stand in for a body as generation does and makes kickers of the cards' own ranks, without checking a kicker against the wild cards the body takes, and on recorded hands it differs from generation in about 0.2% of tests. `last_rooms` returns the counts, and `rooms` tests one deal, such as the true hands.

A villager's `cooperation` adds that many win-rate points per unit of room to a peasant play's worth; a negative value is spite. `search_styles.gd` has `helpful` (0.2), `spiteful` (-0.2) and `helpful_chains`, which also likes chains. `--partner NAME` seats the villager under test in the first peasant seat on even deals and the second on odd, with NAME in the other; without it both peasants are the villager under test. `--band F`, `--liking F` and `--cooperation F` replace those traits of the villagers under test, not the partner's. The rows add `room_true`, the share of ranked peasant decisions whose play taken has room on the true hands, `room_estimate`, the mean room the ranking gave it, and `own_out_share`, the share of side A's wins as the peasants in which the tested seat went out. Pushing a `coop/<name>` tag runs only the setups that measure the pool, the cutoff, cooperation and gentler traits.

## Habits

A decision can give each seat a bonus per play kind, which the rollout policy adds to the score of every play of that kind the seat weighs, as `CandidateScorer` adds `BotConfig.type_bias`. The weights array may end with one table of the bonuses, three seats of fifteen values each, which the rollouts and the replay that weighs dealt worlds both play by, or with two, the first for the rollouts and the second for the replay. With none every bonus is zero and every result is what it was without them. The Medium policy consults its scorer only to choose among replies and between replying and passing, and to lead when every group of its hand is a control, so a bonus moves few of its plays: in the recorded rollouts with bonuses from 0.3 to 3.1 (`habits`), 29 of 5,280 rollouts differ from the same rollouts without them.

`search_styles.gd` takes `--their-liking GROUPS:SIZE`, which gives every side B seat a `type_bias` of SIZE for the hand types of the named groups (`trios`, `pairs`, `chains`, `bombs`, joined by `+`), `--model none|rollouts|both` for side A's ranking, which gives B's seats that bias in its rollouts, or in its rollouts and the replay, and `--model-size F` for a model whose size differs from the truth. SIZE is in the scorer's units, points of hand value: `PlayerStyle.mirror` gives a hand type's share of the player's plays times 2.0. A size of 0 names the types without a habit, so `--their-liking pairs:0 --model both --model-size 0.8` prices a wrong memory. The rows add the options, `their_plays`, B's plays, and `their_liked_share`, the share of them of the liked types. Pushing a `habits/<name>` tag runs only the setups that measure them.

## Lead habits

A seat can also have a lead habit, which no GDScript bot has: a liking per play kind. When the seat leads and neither going out, a forced win nor feeding a teammate decides the lead, it leads the weakest of the groups of its hand whose kind it likes best, if that liking is above zero; otherwise it leads as Medium does. The groups are those the weakest-group rule weighs: the hand's best split into plays without its controls (2s, jokers and bombs), so a habit never breaks a group up, and a liking for bombs or the rocket changes no lead. A group's kind is the kind of the play it is led as: a trio or an airplane the split gave kickers is a trio with a single or a pair, or an airplane with wings, unless a kicker is a 2 or a joker, in which case the policy leads it bare and its kind is the bare trio or airplane. The habit is decided by the hand alone, so a rollout is still decided by its deal and its first play. With every liking at zero or below each rollout is what it was: the recorded rollouts replay move for move with them. A liking for pairs moves 1,536 of the 3,600 recorded leads of seats with no habit to a pair.

The weights array may end with four tables of three seats of fifteen values: the bonuses for the rollouts, the bonuses for the replay, the lead likings for the rollouts and the lead likings for the replay. `decide` returns the rollout policy's play for the position's seat on one deal, with that seat's habits from the rollout tables, so a tool can seat a habitual Medium without a GDScript copy of the habit.

`search_styles.gd` takes `--their-lead GROUPS` with `--against medium`, which seats in every side B seat a Medium deciding through `decide` with a liking of 1 for the hand types of the named groups (`SearchHabitualSeat`), or `--their-villager NAME`, which seats a prototype villager there, ranking on uniform deals with side A's budget. `--model rollouts` or `both` then gives B's seats in A's rankings the lead habit B has, or the one `--model-lead GROUPS` names: for a villager the hand types it likes, or for a plain Medium a memory that is wrong. GDScript has no lead habit, so `--check` compares no ranking whose rollouts model one; it does compare the first 400 decisions of a habitual seat, decided again with no liking, with `Bot.decide_play` for its Medium config. The rows add the options, `their_leads`, `their_liked_lead_share`, the share of B's leads of the types it leads by habit (or that A models, or that the villager likes), `their_liked_open`, the leads on which B could have led one of those types, `their_liked_open_share`, the share of those on which it did, and `their_policy_checked` and `their_policy_differences`. Pushing a `leads/<name>` tag runs only the setups that measure them.

`cargo fmt --all --check` and `cargo clippy --workspace --all-targets --release -- -D warnings` must pass.
