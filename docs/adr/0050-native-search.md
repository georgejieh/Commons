# ADR 0050: The Expert search can run in a native library

- Status: Proposed (2026-12-12). A measured prototype exists; the game does not use it.

## Context

The Expert tier decides by search: it deals the unseen cards up to 48 times and plays each deal out for up to three candidate plays, with the Medium policy at every seat ([ADR 0030](0030-searched-decisions.md)). In GDScript one full search takes about a second on one thread of the development PC, against a deadline of 300 ms. The game therefore spreads samples over worker threads, stops at the deadline, and decides on the samples that finished. Three costs follow:

- How well Expert plays depends on the player's processor. A decision that finishes fewer than 12 samples keeps the unsearched play.
- A decision depends on the clock, so every searched decision is written to the run record for replay.
- The tools that play many games (balance, soak, tournament) spend most of their time in rollouts, and the nightly balance run lowers Expert to 12 samples to fit its time limit.

Nothing else in the game is slow enough to matter: classification, move generation and the other tiers' decisions take microseconds to a few milliseconds ([docs/perf.md](../perf.md)).

## Decision

Proposed: keep the rules and the policy in GDScript as the reference, and run the rollouts of a search in a Rust library called once per decision.

The prototype in `native/` does this without changing the game:

- `native/search` is a Rust library with no engine dependency. It holds the parts a rollout reaches: patterns, the comparator, lean move generation, rule sets, wild ranks, the per-seat tables, the hand decomposer with its memo, and the Medium lead and follow policy. Its entry point, `roll_many`, takes one position, the sampled deals and the candidate plays, and returns a win or a loss for each pair.
- `native/search_gd` wraps `roll_many` as a GDExtension class with the `godot` crate (gdext 0.5.6, API level 4.7). Inputs and results cross as packed arrays, so a decision is one call.
- Choosing the candidates, dealing the unseen cards and picking the best play stay in GDScript. Weights and rules are read from the loaded Resources and passed in.
- `tools/search_fixtures.gd` plays seeded deals and records every rollout of every searched decision: its inputs, its winner and each move. The library's tests replay the records and compare move by move.
- `tools/native_search_bench.gd` loads the extension by path, runs the same decisions through `ExpertSearch.roll` and through the extension, checks the results match and times both.

### Measurements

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
| Encoding and the call, per decision | about 0.2 ms |

The records cover plain rules, one and two wild ranks, big bombs, an edited deck, Cadre tables that differ by seat, wild ranks for one seat, and the alternate rule switches, with Expert as landlord and as peasant in each. No recorded decision starts with a bomb already in the trick.

The library is 1.45 MB on Windows and builds in about 75 seconds from clean with the GNU toolchain. Linux and macOS builds were not made.

## Consequences

If adopted:

- A full search fits in about 10 ms on one thread, so every decision can finish all its samples on any supported processor, and the worker pool, the deadline and the grace period are no longer needed for strength.
- `core/` stops being GDScript only. The rule that `core/` is pure logic with no engine dependency still holds for the library, which has none.
- The policy exists twice. Every change to a rule or to the Medium policy must be made in both, and the recorded-rollout test must run in CI to catch a difference. GDScript stays the reference: the game's own rules, legality checks and the other tiers do not use the library.
- Releases build the library for Windows, Linux and macOS in CI and ship it with the game; the macOS library is signed before the app that bundles it. The pack check and the export presets need entries for it.
- Anyone changing the searched policy needs a Rust toolchain as well as Godot.
- gdext is at version 0.5 and announces occasional breaking changes. Its support for calls from several engine threads is marked experimental, so the extension is called from one thread.

Open before adoption:

- Whether a search that always finishes can replace the written record of searched decisions. That needs the same result on every platform, so the scoring arithmetic must be checked for operations whose results differ between platforms.
- A decision that starts with a bomb in the trick has no record yet.
- The win rate of an Expert that always finishes 48 samples against the present one, and whether to spend the time saved on more samples.
