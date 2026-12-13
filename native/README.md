# Native search

A Rust port of the rollout that the Expert bot's search runs, and a GDExtension that exposes it to GDScript. It is a measured prototype: the game does not load it. [ADR 0050](../docs/adr/0050-native-search.md) has the reasons and the measurements.

| Path | Contents |
| --- | --- |
| `search/` | The library, with no engine dependency: patterns, move generation, the Medium policy, the rollout, `roll_many`, dealing the unseen cards, dealing them by what the table has shown, and ranking every play by sequential halving |
| `search/tests/replay.rs` | Replays rollouts recorded from GDScript and compares every move |
| `search/tests/rank.rs` | Deals every recorded sample and compares it with the hands GDScript dealt, and checks the ranking against the recorded results |
| `search/tests/infer.rs` | Replays recorded rollouts as rounds played so far, weighs hand-built worlds and checks the resampling |
| `search/examples/bench.rs` | Times the recorded rollouts |
| `search/examples/rank_bench.rs` | Times rankings of the recorded decisions |
| `search_gd/` | The GDExtension class `NativeSearch`, with `roll_many`, `rank`, `rank_inferred` and `deals`, built with the `godot` crate, and its `.gdextension` file |

The folder holds a `.gdignore` file, so the editor does not import it, and nothing in the game loads the extension. `tools/native_search_bench.gd` loads it by path.

## Build and test

You need a stable Rust toolchain (built here with 1.100.1) and Godot 4.7.2. Run the Godot commands from the repository root and the cargo commands from `native/`.

```bash
godot --headless --path . --script res://tools/search_fixtures.gd -- --deals 2
```

Plays seeded deals and writes the recorded rollouts, with what each decision's unseen cards are dealt from and the hands dealt, to `native/search/tests/fixtures/` (about 6 MB, not committed). Takes about five minutes. Add `--seed N`, `--variants a,b` or `--out DIR`.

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

Plays seeded duplicate deals for each prototype villager against Hard. The villager ranks its plays through `rank`: its own policy's play first, which is never dropped, then one play for each group of plays that differ only in their kickers (the one the policy's scorer rates highest). Another play stands above the policy's only when it wins by the Expert's margin on the same deals. The villager then picks from the ranking by its traits: a liking per hand type added to each play's win estimate, the place it takes in that order, and a chance of taking a lower one, both only among plays whose estimate is within its band of the best. Writes a row per villager to `reports/search_styles.csv` and prints the distance between the villagers' hand-type shares. Add `--villager NAME`, `--budget N` (rollouts a decision, 1,000 unless set), `--first N` (4), `--keep N` (2), `--margin F` (the stock Expert's unless set; 0 lets any lead outrank the policy's play), `--oversample N`, `--doubt F`, `--partial F`, `--against medium|hard|expert`, `--wild N`, `--seed S`, `--check N` to compare the first round of N rankings with GDScript, `--extension PATH` or `--out PATH`. Pushing a `styles/<name>` tag runs every villager at 1,000 deals on GitHub Actions, and `best` at other budgets and against Expert.

## Dealing by inference

`rank_inferred` deals `oversample` candidate worlds for each world a ranking plays and weighs each by how well it explains the plays so far. It rebuilds every seat's hand at the first lead (the hand dealt now plus the cards the seat has played) and replays the round. At each past decision of another seat, the rollout policy decides from that hand: a decision it makes as the seat did keeps the weight, a play where the seat played another play multiplies it by `partial`, and a pass where the seat played, or the other way round, by `doubt`. Systematic resampling then draws the worlds the ranking plays, and a shuffle with the same stream orders them. Each candidate costs one replay, about one rollout. A ranking of 1,000 rollouts with 4 deals a play first and 2 plays kept plays about 450 to 500 deals, because the two plays left share the rest of the budget on new deals, so inference adds about `450 * oversample` replays a decision: with `oversample` 4 a decision takes about three times as long. The other seats are modelled as the rollout policy, plain Medium, so a seat that plays otherwise, such as Hard or a person, is explained less well.

`search_styles.gd` takes `--oversample N` (0 or 1 for none), `--doubt F` and `--partial F` (the doubt unless given), and writes the distance of the dealt hands from the true ones, uniform and inferred on the same decisions, by stage of the game, to a second CSV named after `--out` with `_hands` added.

`cargo fmt --all --check` and `cargo clippy --workspace --all-targets --release -- -D warnings` must pass.
