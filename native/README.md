# Native search

A Rust port of the rollout that the Expert bot's search runs, and a GDExtension that exposes it to GDScript. It is a measured prototype: the game does not load it. [ADR 0050](../docs/adr/0050-native-search.md) has the reasons and the measurements.

| Path | Contents |
| --- | --- |
| `search/` | The library, with no engine dependency: patterns, move generation, the Medium policy, the rollout, `roll_many`, dealing the unseen cards, dealing them by what the table has shown, ranking every play by sequential halving, and the room a peasant's play leaves its side |
| `search/tests/replay.rs` | Replays rollouts recorded from GDScript and compares every move |
| `search/tests/rank.rs` | Deals every recorded sample and compares it with the hands GDScript dealt, and checks the ranking against the recorded results |
| `search/tests/infer.rs` | Replays recorded rollouts as rounds played so far, weighs hand-built worlds and checks the resampling |
| `search/tests/cost.rs` | Checks that a ranking on inferred deals with no pool weighs every candidate and rolls out every deal, and that a pool bounds the replays and the deals per play |
| `search/tests/room.rs` | Checks the room test against lean move generation and on hand-built deals |
| `search/examples/bench.rs` | Times the recorded rollouts |
| `search/examples/rank_bench.rs` | Times rankings of the recorded decisions |
| `search_gd/` | The GDExtension class `NativeSearch`, with `roll_many`, `rank`, `rank_inferred`, `begin_rank`, `is_ranked`, `take_ranking`, `deals` and `rooms`, built with the `godot` crate |

The folder holds a `.gdignore` file, so the editor does not import it. `native_search.gdextension` at the repository root loads the library from `native/bin/`, where `bash tools/build_native.sh` puts it.

## Build and test

You need a stable Rust toolchain (built here with 1.100.1) and Godot 4.7.2. Run the Godot commands from the repository root and the cargo commands from `native/`.

```bash
godot --headless --path . --script res://tools/search_fixtures.gd -- --deals 2
```

Plays seeded deals and writes the recorded rollouts, with what each decision's unseen cards are dealt from and the hands dealt, to `native/search/tests/fixtures/` (about 6 MB, not committed). Takes about five minutes. Add `--seed N`, `--variants a,b` or `--out DIR`.

```bash
cargo test --workspace --release
```

Replays every recorded rollout. It fails with the name of the tool above when no records exist. Set `SEARCH_FIXTURES` to read them from another folder; only the files named after the tool's variants are read.

```bash
cargo run --release --example bench -- 5
```

Times the recorded rollouts in plain Rust, best of five. `cargo run --release --example rank_bench -- 1000 4 2` times rankings of the recorded decisions with a budget of 1,000 rollouts, 4 deals a play in the first round and 2 plays kept.

```bash
bash tools/build_native.sh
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

Plays seeded duplicate deals for each prototype villager against Hard. The villager ranks its plays through `rank`: its own policy's play first, which is never dropped, then one play for each group of plays that differ only in their kickers (the one the policy's scorer rates highest). Another play stands above the policy's only when it wins by the Expert's margin on the same deals. The villager then picks from the ranking by its traits: a liking per hand type and, as a peasant, a cooperation times the play's room added to each play's win estimate, the place it takes in that order, and a chance of taking a lower one, both only among plays whose estimate is within its band of the best. Writes a row per villager to `reports/search_styles.csv` and prints the distance between the villagers' hand-type shares. Add `--villager NAME`, `--partner NAME`, `--band F`, `--liking F`, `--cooperation F`, `--budget N` (rollouts a decision, 1,000 unless set), `--first N` (4), `--keep N` (2), `--margin F` (the stock Expert's unless set; 0 lets any lead outrank the policy's play), `--oversample N`, `--doubt F`, `--partial F`, `--pool N`, `--against medium|hard|expert`, `--wild N`, `--seed S`, `--check N` to compare the first round of N rankings with GDScript, `--extension PATH` or `--out PATH`. Pushing a `styles/<name>` tag runs every villager at 1,000 deals on GitHub Actions, and `best` at other budgets and against Expert.

## Dealing by inference

`rank_inferred` deals `oversample` candidate worlds for each world a ranking plays and weighs each by how well it explains the plays so far. It rebuilds every seat's hand at the first lead (the hand dealt now plus the cards the seat has played) and replays the round. At each past decision of another seat, the rollout policy decides from that hand: a decision it makes as the seat did keeps the weight, a play where the seat played another play multiplies it by `partial`, and a pass where the seat played, or the other way round, by `doubt`. Systematic resampling then draws the worlds the ranking plays, and a shuffle with the same stream orders them. Each candidate costs one replay, about one rollout. A ranking of 1,000 rollouts with 4 deals a play first and 2 plays kept plays about 450 to 500 deals, because the two plays left share the rest of the budget on new deals, so inference adds about `450 * oversample` replays a decision: with `oversample` 4 a decision takes about three times as long. The other seats are modelled as the rollout policy, plain Medium, so a seat that plays otherwise, such as Hard or a person, is explained less well.

A rollout is decided by its deal and its first play, so a ranking rolls each play out once on each distinct deal and counts the result again when the deal comes back; the same holds for a candidate world dealt twice, which is replayed once. `pool` keeps at most that many worlds for a decision, drawn from `oversample * pool` candidates, and no play is given more deals than the pool holds. With `pool` 0 the ranking is the one every candidate weighed gives.

`search_styles.gd` takes `--oversample N` (0 or 1 for none), `--doubt F`, `--partial F` (the doubt unless given) and `--pool N`, and writes the distance of the dealt hands from the true ones, uniform and inferred on the same decisions, by stage of the game, to a second CSV named after `--out` with `_hands` added. Its rows count the replays, the past decisions replayed and the rollouts actually played per decision.

## Room for the partner

For each ranked play of a peasant, the ranking counts the deals on which the play leaves room for its side: the landlord holds no play that beats the standing play without a bomb or the rocket, and the partner owns the standing play or holds one that beats it the same way. The standing play is the play, or for a pass the play on the table and its owner, so a pass on the landlord's play never has room. The landlord's rankings count none. The test reads per-rank counts, one pass over the ranks for each shape, and answers as lean move generation does; with wild ranks it lets wild cards stand in for a body as generation does and makes kickers of the cards' own ranks, without checking a kicker against the wild cards the body takes, and on recorded hands it differs from generation in about 0.2% of tests. `last_rooms` returns the counts, and `rooms` tests one deal, such as the true hands.

A villager's `cooperation` adds that many win-rate points per unit of room to a peasant play's worth; a negative value is spite. `search_styles.gd` has `helpful` (0.2), `spiteful` (-0.2) and `helpful_chains`, which also likes chains. `--partner NAME` seats the villager under test in the first peasant seat on even deals and the second on odd, with NAME in the other; without it both peasants are the villager under test. `--band F`, `--liking F` and `--cooperation F` replace those traits of the villagers under test, not the partner's. The rows add `room_true`, the share of ranked peasant decisions whose play taken has room on the true hands, `room_estimate`, the mean room the ranking gave it, and `own_out_share`, the share of side A's wins as the peasants in which the tested seat went out. Pushing a `coop/<name>` tag runs only the setups that measure the pool, cooperation and gentler traits.

## Ranking without waiting

`begin_rank` takes the arguments of `rank_inferred`, copies them on the calling thread and ranks on a thread of its own, which never calls into the engine. `is_ranked` says, without waiting, whether the ranking has finished, and `take_ranking` returns what `rank_inferred` would have returned, waiting if it must, and fills `last_deals`, `last_rooms` and `last_cost`. Only one ranking per object runs at a time: `begin_rank` refuses another until the first is taken. An object freed while its ranking runs does not wait for it; the thread finishes on its own, its result is dropped, and the library waits for any such thread before it is unloaded.

`cargo fmt --all --check` and `cargo clippy --workspace --all-targets --release -- -D warnings` must pass.
