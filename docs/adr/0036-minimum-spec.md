# ADR 0036: The minimum-spec machines

- Status: Accepted (2026-11-19)

## Context

Performance budgets are measured "on the minimum-spec machine", which needs a definition. Most figures in [docs/perf.md](../perf.md) were taken on the development PC, which has a desktop CPU and a discrete GPU. [ADR 0016](0016-measurement-machine.md) allowed it as a stand-in. This record replaces that stand-in for every budget in the conventions table.

## Decision

Two reference machines. The game is supported on anything at or above either.

| | Laptop | Handheld |
| --- | --- | --- |
| Machine | A 2017-class thin laptop | Steam Deck (LCD, 2022) |
| CPU | Intel Core i5-8250U: 4 cores, 8 threads, 15 W | AMD APU, Zen 2: 4 cores, 8 threads |
| Graphics | Intel UHD Graphics 620, integrated | Integrated, 8 RDNA 2 compute units |
| Memory | 8 GB, shared with graphics | 16 GB, shared with graphics |
| Screen | 1920x1080 | 1280x800 |
| System | Windows 10 or 11, 64-bit | SteamOS 3 |
| Storage | SSD | The Deck's own |

- A measurement on a slower laptop (older or lower-power CPU, integrated graphics) also counts as a minimum-spec measurement and is recorded with the machine's name.
- The renderer stays Compatibility (`gl_compatibility`), which Godot offers for older and integrated graphics.
- `tools/perf_budget.gd` measures every budget and writes a report with the machine's name, each budget, the measurement and a verdict. Headless it covers the rules, the bots, the save and static memory. In a window it adds frame time during play, startup to the title and resident memory. The report from each reference machine is committed in `docs/perf.md`.
- Until a reference machine is measured, `docs/perf.md` carries the development PC's and the CI runner's figures, each labelled as a stand-in.

## Consequences

- Frame time, startup and resident memory need a window on a reference machine. Someone runs the one command on each machine, or on a slower one, and commits the report.
- A budget that misses on a reference machine is fixed and measured there again.
- The store page's system requirements come from this table.
- Why these two:
  - The Deck is one specification apart from its storage, so a result on it holds for nearly everyone who has one. [ADR 0034](0034-text-size.md) sizes text for its screen.
  - A 15 W four-core chip of 2017 with integrated graphics is the kind of machine a player without a gaming PC has. 8 GB names the machine fully; the game's own budget is 512 MB.
  - Both have 8 threads, so an Expert villager searches on 7 worker threads on either ([ADR 0030](0030-searched-decisions.md)). The deadline is a clock, not a count, so a slower machine gives a weaker search and not a longer wait. The 400 ms p99 still has to be measured there.
- Rejected: the development PC (its GPU passes the GPU budgets by a margin that says nothing about integrated graphics); the CI runner (the playtest workflow forces software rendering, so its frame times say nothing about a real GPU); a looser definition such as "any integrated graphics" (no measurement could be repeated or compared).
