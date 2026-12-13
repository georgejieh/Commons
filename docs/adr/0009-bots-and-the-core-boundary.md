# ADR 0009: Bots and the core boundary

- Status: Accepted (2026-10-31). Revised 2026-12-13: the search, the deadline and the worker pool are superseded by [ADR 0050](0050-native-search.md); bots in `core/` still see no thread, and the call into the native library is made in `game/bots/`.

## Context

Bots live in `core/`, which bans engine singletons and must run headless. They need three things that normally use one: a time budget, a worker thread pool, and a record of why a play was chosen in debug builds only.

## Decision

Bots stay pure, and the caller supplies what they need.

- **Time.** `BotBudget` holds a deadline and an injected clock `Callable`. `game/` and `tools/` supply a real clock and tests supply a fake one. A budget with no clock never expires, so a decision with no deadline is repeatable.
- **Threads.** `ExpertSearch` is a pure function over a job. `ExpertRunner` in `game/bots/` dispatches jobs on the worker pool and enforces the deadline. `core/` never sees a thread.
- **Rationale.** GDScript has no conditional compilation and an exported script keeps its string constants, so a string behind a debug check would still ship. Bots return an integer `BotRationale.Code`. No build carries readable text for it.

## Consequences

- An expired deadline can change a decision, so only callers that pass a real clock can lose determinism. Harnesses that must replay exactly pass no clock.
- Rejected: allowing `Time`, `WorkerThreadPool` and `OS` in `core/bots/`, which breaks the layer rule and ties decisions to the machine, and moving bots out of `core/`, which stops them being tested as pure logic.
