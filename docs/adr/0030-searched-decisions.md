# ADR 0030: Expert decisions run under a deadline and are written down

- Status: Accepted (2026-11-15). Revised 2026-11-17: the search runs off the command thread and a running sample has a grace period. Revised 2026-12-13: the search, the deadline and the worker pool are superseded by [ADR 0050](0050-native-search.md); every villager's play is still written to the run record and replayed from it, and the loop still stands still for a play answered outside it.

## Context

The Expert bot tier searches: up to 48 deals of the unseen cards, with up to three candidate plays played out in each. The other tiers answer from rules and are cheap. An unlimited search on the thread that handles the player's command is far outside the budget of a p99 under 400 ms ([ADR 0011](0011-tier-strength-bar.md), [docs/perf.md](../perf.md)). Two families play Expert: Ma, who joins the village after three finished runs, and Tang, after five.

A deadline cannot simply be added, because of how saves work. A run save is a checkpoint plus the player's commands since; loading replays the commands and the villagers decide again as it goes. A decision that depends on a clock is not repeatable, so a replay could differ from what the player saw.

## Decision

1. `BotConfig` says whether a tier searches, so a later searching tier is covered in one place.
2. `RunLoop` takes an optional searcher for a searching seat. With none, it calls `Bot.decide_play` with an unlimited budget. The tournament and the balance harness use no searcher, so they stay repeatable.
3. The game supplies `ExpertRunner` (`game/bots/expert_runner.gd`). It spreads samples over every processor thread but one, which leaves a thread for the table. At the deadline (`expert_deadline_usec`, 300 ms, in `data/bots/default_weights.tres`) it starts no more samples and decides on those finished. A running sample has `expert_grace_usec` (60 ms) past the deadline, then stops between two steps of its rollout and counts as unfinished. Core has no clock: the runner hands each sample a `BotBudget`.
4. Every decision by a searching seat is written to the run record, whether or not the search overturned the policy's play, since either can depend on the clock. The list holds the seat and the card IDs played, or a pass, in order, and is cleared with the commands at each checkpoint (`core/run/searched_decisions.gd`).
5. Replay reads the list and nothing else. The list is handed to the loop before the checkpoint resumes, because villagers can act before the first replayed command. The load fails if the next entry is for another seat, is not a legal play there, if the list runs out while a command remains, or if entries are left over. A list that runs out inside the last command is not a fault: the game also saves at state moves, which can fall before the villagers have played, and those plays were never shown. They are decided live.
6. A save from before this record is marked as holding no written decisions and replays with the unlimited search, as it was made.

### The loop stands still for a search

The game does not wait for an Expert villager on the command thread.

- `RunLoop.Awaiting` has the value `VILLAGER_SEARCH`. When `SearchedDecisions.answered_outside` is set and a searching seat is to play live, the loop sets it and returns, as it does for the player. `RunLoop.search_request()` gives the search a `SearchRequest`: the seat and copies of its view, legal moves, rules and config. `RunLoop.villager_play(play)` takes the play, checks it as any bot's play is checked, writes it with the decisions and plays on. Player commands are refused while the loop waits for a villager.
- The flag is off by default, so every tool and test plays as before, and core gets no thread or clock.
- `ExpertRunner.start` begins a decision and returns at once; `is_finished` is polled. In the tree, `VillagerSearches` (`game/bots/villager_searches.gd`) runs the search and hands the play to `RunController`, which flushes the log, saves and seals the second book. A search for a loop the controller let go of finishes and is discarded. Leaving the tree waits for every running search.
- A save written while a villager thinks ends before its play. It loads, the loop comes back waiting for that villager, and the search starts again. No schema change.
- A villager's play can end a round and bank Grain, so the second book is sealed again after the play ([ADR 0022](0022-the-file-and-unofficial-builds.md)). While a villager thinks, the detectors correct nothing, so a figure changed from outside during the search is sealed in with the play.

## Consequences

- Loading a save in the middle of a Quota does not repeat every search made so far.
- A decision ends about 360 ms after it begins on any machine. `tools/expert_deadline.gd` measures what players get, with the same thread count the game uses; an Expert finishes a few samples fewer for the thread left free.
- One command can be followed by two Expert decisions, so the pause after a play can reach about two deadlines. The p99 target applies to a decision, not to that pause.
- The harness keeps the unlimited search. Because that is slow, `--expert-samples` lowers how many deals an Expert samples, never below the 12 a search needs before it may overturn the policy, and the report says so. How much weaker that makes Expert villagers is not measured.
- Rejected: a deadline with no written list (replays would differ), and waiting on the command thread (the table stalls).
