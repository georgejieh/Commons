# Native search

A Rust port of the rollout that the Expert bot's search runs, and a GDExtension that exposes it to GDScript. It is a measured prototype: the game does not load it. [ADR 0050](../docs/adr/0050-native-search.md) has the reasons and the measurements.

| Path | Contents |
| --- | --- |
| `search/` | The library, with no engine dependency: patterns, move generation, the Medium policy, the rollout and `roll_many` |
| `search/tests/replay.rs` | Replays rollouts recorded from GDScript and compares every move |
| `search/examples/bench.rs` | Times the recorded rollouts |
| `search_gd/` | The GDExtension class `NativeSearch`, built with the `godot` crate, and its `.gdextension` file |

The folder holds a `.gdignore` file, so the editor does not import it, and nothing in the game loads the extension. `tools/native_search_bench.gd` loads it by path.

## Build and test

You need a stable Rust toolchain (built here with 1.100.1) and Godot 4.7.2. Run the Godot commands from the repository root and the cargo commands from `native/`.

```bash
godot --headless --path . --script res://tools/search_fixtures.gd -- --deals 2
```

Plays seeded deals and writes the recorded rollouts to `native/search/tests/fixtures/` (about 6 MB, not committed). Takes about five minutes. Add `--seed N`, `--variants a,b` or `--out DIR`.

```bash
cargo test --workspace --release
```

Replays every recorded rollout. It fails with the name of the tool above when no records exist. Set `SEARCH_FIXTURES` to read them from another folder.

```bash
cargo run --release --example bench -- 5
```

Times the recorded rollouts in plain Rust, best of five.

```bash
cargo build --release -p search_gd
godot --headless --path . --script res://tools/native_search_bench.gd -- --deals 1
```

Builds the extension, then runs the same decisions through GDScript and through the extension, checks the results match and prints both times. The GDScript side takes several minutes.

```bash
godot --headless --path . --script res://tools/search_strength.gd -- --deals 100 --samples 192
```

Plays seeded deals twice with sides swapped, an Expert with the given search size against Hard, and writes its win rate to `reports/search_strength.csv`. Add `--candidates N`, `--margin F`, `--against expert`, `--wild N`, `--big-bombs`, `--seed S`, `--check N` to compare the first N searched decisions with GDScript, or `--out PATH`. Pushing a `strength/<name>` tag runs a set of search sizes at 1,500 deals each on GitHub Actions.

`cargo fmt --all --check` and `cargo clippy --workspace --all-targets --release -- -D warnings` must pass.
