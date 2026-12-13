# Performance measurements

Each measurement names its machine and the command that produced it. The development PC stands in for minimum spec until the minimum-spec machines are measured ([ADR 0016](adr/0016-measurement-machine.md), [ADR 0036](adr/0036-minimum-spec.md)).

## 2D table

Machine: Intel Core i7-6700K, NVIDIA GeForce GTX 1060 6 GB, 32 GB RAM, Windows 10 Pro 19045, Compatibility renderer, vsync on. Date: 2026-11-03.

```bash
godot --path . --script res://tools/table_perf.gd -- --seconds 40
```

A seeded Set played by a bot at the table's real pacing until the Set ends (1,613 frames):

| Measure | Result |
| --- | --- |
| Mean frame time | 16.67 ms (60.0 fps) |
| Median frame time | 16.67 ms |
| p99 frame time | 16.73 ms |
| Scene nodes while a round is in play | 576 at every sample, so no node is made during a round |

### With the art pass and the print post-process

Same machine and command, with the generated art and the full-screen post-process shader (1,606 frames):

| Measure | Result |
| --- | --- |
| Mean frame time | 16.67 ms (60.0 fps) |
| Median frame time | 16.66 ms |
| p99 frame time | 17.72 ms |
| Scene nodes while a round is in play | 758 at every sample |

The GPU cost of the post-process pass alone is in the post-process section below.

### 54-card stress case and the 80-view pool

Same machine, 2026-11-04. The pool is 80 views: a full 20-card hand plus a long play in each of the three lanes needs more than 60.

```bash
godot --path . --script res://tools/table_perf.gd -- --seconds 20 --stress
```

All 54 deck cards bound to pooled views on the table at once, each moved every frame (1,201 frames):

| Measure | Result |
| --- | --- |
| Mean frame time | 16.66 ms (60.0 fps) |
| p99 frame time | 17.08 ms |
| Scene nodes | 807 at every sample |

The normal 40-second Set on the same build: mean 16.66 ms (60.0 fps), p99 16.85 ms, 806 nodes at every sample while a round is in play.

## Post-process GPU cost

Same machine, 2026-11-04. The tool times the GPU each frame with the viewport's render timer (`RenderingServer.viewport_get_measured_render_time_gpu`) while a seeded Set plays. It turns the pass on and off every 60 frames, skips 5 frames after each switch, and takes the difference of the medians.

```bash
godot --path . --script res://tools/table_perf.gd -- --seconds 30 --post-ab
```

Five 30-second runs of each version of the screen sampler, in ms of GPU time per frame:

| Screen texture | Run 1 | Run 2 | Run 3 | Run 4 | Run 5 | Median |
| --- | --- | --- | --- | --- | --- | --- |
| `filter_linear_mipmap` (before) | 0.962 | 0.745 | 0.364 | 0.924 | 0.748 | 0.748 |
| `filter_linear` (shipped) | 0.759 | 0.219 | 0.223 | 1.015 | 0.221 | 0.223 |

The pass never samples a lower mip, so building mipmaps of the screen copy each frame is wasted work. Dropping them changes nothing on screen.

Runs 1 and 4 of the shipped version had pass-off baselines of 0.85 ms and 3.26 ms, against about 0.65 ms in the other runs. This points to the GPU running at lower clocks for the whole run, not to the pass. Run 4, at those low clocks, measured 1.015 ms, just over the 1 ms budget. The minimum-spec machines are to measure it again ([ADR 0036](adr/0036-minimum-spec.md)).

## Dread layers GPU cost

Same machine, 2026-11-04. The table is held still at its worst board state: both meters at 90 and the last corruption stage. Horror intensity switches between 0 and 1 every 60 frames, with the print pass on throughout.

```bash
godot --path . --script res://tools/table_perf.gd -- --seconds 30 --horror-ab
```

| Run | 1 | 2 | 3 | 4 | 5 | Median |
| --- | --- | --- | --- | --- | --- | --- |
| Dread layers, ms of GPU per frame | 0.093 | 0.064 | 0.048 | -0.160 | 0.046 | 0.048 |

Run 4 ran at low GPU clocks (a 5.2 ms baseline), and its negative difference is noise. Together with the print pass (median 0.223 ms), the full-screen work costs about 0.27 ms, inside the post-process pass's 1 ms budget.

## Texture memory

`tools/texture_budget.gd` loads a seeded run on the table with every Cadre slot filled and reads the profiler's texture-memory monitor (`Performance.RENDER_TEXTURE_MEM_USED`). It runs in CI (`.github/workflows/playtest.yml`, software OpenGL under xvfb) and fails the step when texture memory is over the 128 MB budget.

| Build | Texture memory | Result |
| --- | --- | --- |
| Before (every asset at full size) | 170.4 MB | Over |
| Large art capped at 512 px on import, icons packed into one atlas | 89.2 MB | Pass |
| 18 more Cadres with art, Cadre art capped at 384 px | 125.0 MB peak | Pass |
| Cadre and ending pictures loaded on demand, 18 ending pictures added | 114.3 MB peak | Pass |

The art library preloads backdrops, paper and card art. Cadre and ending pictures load only when shown, through a cache of 12, so the table holds just the Cadres on its board. Stage versions also load only when shown. The tool shows all 54 card faces and measures at stages 0, 4 and 9 in turn, reporting the peak.

## Table light GPU cost

`table_perf.gd --light-ab` switches the table's one `PointLight2D` on and off every 60 frames during play and compares the GPU time per frame, the post-process section's method. It ran on the development PC ([ADR 0016](adr/0016-measurement-machine.md)) with its window on the second monitor (`--screen 1`), five runs of 30 seconds.

| Run | GPU on (ms) | GPU off (ms) | Light cost (ms) |
| --- | --- | --- | --- |
| 1 | 1.003 | 0.737 | 0.266 |
| 2 | 1.029 | 0.750 | 0.279 |
| 3 | 1.007 | 0.746 | 0.261 |
| 4 | 1.890 | 1.495 | 0.395 |
| 5 | 1.016 | 0.753 | 0.263 |

The median cost is 0.266 ms, inside the 1 ms budget. Run 4 ran with the GPU at a lower clock state, which doubled its baseline, as in the post-process runs. Every run held 60 fps with a p99 frame time of 17.2 ms or less. The four normal maps add about 8 MB of texture memory, which leaves the full table near 97 MB of the 128 MB budget.

## The removed GDScript Expert search ([ADR 0030](adr/0030-searched-decisions.md))

These measurements are of the Expert search as it was written in GDScript, which the native search replaced on 2026-12-13 ([ADR 0050](adr/0050-native-search.md)). That search sampled the unseen cards, ran on worker threads and stopped at a deadline of 300 ms. Its code and the tool that timed it no longer exist, so none of this can be measured again. It is kept as the cost the native search was adopted to remove, and as a figure to compare the villager decision rows of the budget against. None of it is a result for the game as it is.

### Decision time at the deadline

Development PC ([ADR 0016](adr/0016-measurement-machine.md)), 2026-11-15, 40 deals from seed 0. The search spread its samples over the worker pool and started no more after the deadline.

| Path | Decisions | Mean | Worst or p99 | Samples finished, of 48 |
| --- | --- | --- | --- | --- |
| At the 300 ms deadline | 601 | not recorded | p99 352.9 ms | mean 32.2; all 48 in 206 decisions; fewest 6 |
| With no limit, one thread | 40 | 889 ms (median 632 ms) | worst 3,796 ms | all 48 |

The 40-deal run took 166 seconds and Expert beat Hard in 0.525 of 80 games with no illegal action. A decision that finished fewer than 12 samples kept the policy's play, so some decisions at the deadline were not searched at all.

The unlimited figures were taken over seeds 0 to 4 of `SelfPlay.deal_from_seed`, with Expert as landlord on even seeds and as both peasants on odd ones, Hard in the other seats, timing only decisions that had a choice to search.

The wait ran on the thread that handled the player's command, so a play could be followed by two deadlines before the player's next turn.

### Off the command thread

Development PC, 2026-11-17, 8 logical processors, so the search had 7 worker threads.

A test ran the run controller in the scene tree, as the game does, with both villagers Expert, and timed every frame that passed while a search was out. It ran headless with no table drawn, so it measured the loop and the scripts and not the renderer. The budget was 50 ms a frame.

| Run | Searches | Frames while thinking | Longest frame | Search time, median | Search time, slowest |
| --- | --- | --- | --- | --- | --- |
| Full suite, before the hard stop | not recorded | not recorded | 14.4 ms | 311 ms | 367 ms |
| Full suite, with the hard stop | 41 | 1,270 | 7.0 ms | 310 ms | 365 ms |

The longest frame that handed a play back to the loop took 6.9 ms.

### Decision time over 1,000 deals

Without a hard stop, the deadline only stopped new samples from starting, and a sample already running finished however long it took. The p99 went over Expert's 400 ms budget:

| 1,000 deals, before the hard stop | Expert against Hard | Illegal actions | p99 | Searched decisions | Samples finished, of 48 |
| --- | --- | --- | --- | --- | --- |
| No wild rank | 0.525 of 2,000 games | 0 | 401.0 ms | 16,407 | mean 26.6; all 48 in 3,861; fewest 2 |
| One wild rank | 0.528 of 2,000 games | 0 | 426.1 ms | 11,222 | mean 25.7; all 48 in 2,897; fewest 0 |

With the hard stop, a sample had 60 ms past the deadline and was then abandoned between two steps of its rollout. 400 deals measured it:

| 400 deals, with the hard stop | Expert against Hard | Illegal actions | p99 | Searched decisions | Samples finished, of 48 |
| --- | --- | --- | --- | --- | --- |
| No wild rank | 0.519 of 800 games | 0 | 363.0 ms | 6,561 | mean 27.5; all 48 in 1,622; fewest 1 |
| One wild rank | 0.530 of 800 games | 0 | 372.7 ms | 4,547 | mean 23.7; all 48 in 1,043; fewest 0 |

Both were inside the 400 ms budget. The p99 was a little past the 360 ms ceiling on samples because it also covered building the search and choosing among the results. Expert stayed ahead of Hard both ways. The runs with the hard stop are 400 deals, not 1,000, so their win rates are less exact than the first table's: over 800 games one standard error is about 0.018.

Part of the first no-wild run shared the machine with other work, which may have raised its p99. The other three runs had the machine to themselves.

## Every budget, by one command ([ADR 0036](adr/0036-minimum-spec.md))

```bash
godot --headless --path . --script res://tools/perf_budget.gd -- --out reports/perf_budget.md
godot --path . --script res://tools/perf_budget.gd -- --windowed-rows --out reports/perf_budget.md
```

The first command measures the rows that need no window. The second, in a window, adds startup, frame time, node instancing and resident memory with the table open. The report names the machine and gives each row a verdict; a row that is not measured says so and is never a pass.

### Stand-in: the development PC

This is not a minimum-spec machine. Intel Core i7-6700K, 8 logical processors, 32 GB, Windows 10, headless, seed 0, commit `a997c15` plus the tool, 2026-11-19.

| Row | Budget | Measured | Result | Samples |
| --- | --- | --- | --- | --- |
| Hand classification | under 50 us a call | median 8 us, p99 20 us, worst 85 us | Pass, judged on p99 | 20,000 calls |
| Legal moves, 20-card hand | median under 1 ms | median 0.17 ms, p99 1.25 ms | Pass | 2,000 hands |
| Bot decision, Easy | median under 30 ms, p99 under 100 ms | median 0.21 ms, p99 0.55 ms | Pass | 2,363 decisions |
| Bot decision, Medium | the same | median 0.40 ms, p99 3.02 ms | Pass | 1,674 decisions |
| Bot decision, Hard | the same | median 0.59 ms, p99 3.56 ms | Pass | 1,789 decisions |
| Save file size | under 64 KB | 5.8 KB | Pass | the largest autosave of a run of 8 Sets |
| Save time | under 50 ms | median 8.1 ms, worst 13.3 ms | Pass | 40 repetitions |
| Load time, the file | under 50 ms | median 4.5 ms, worst 6.0 ms | Pass | 40 repetitions |
| Resume time | none | median 101 ms, worst 133 ms | Reported | 40 repetitions |
| Run reads per table event | p99 under 200 us | median 7 us, p99 23 us | Pass | 2,000 events |
| Static memory, run loaded | none of its own | 100 MB | Reported | once |
| Resident memory, headless | under 512 MB | 194 MB | Pass, as a floor | once |
| Startup to title | under 5 s | not measured | Not measured | needs a window |
| Frame time during play | under 16.6 ms | not measured | Not measured | needs a window |
| Nodes made during a round | none | not measured | Not measured | needs a window |
| Resident memory, table open | under 512 MB | not measured | Not measured | needs a window |

Notes on what the figures cover:

- **Resume time** is what the Continue button costs: the file is loaded, then the run's record is replayed to where it was. It grows with the run; this run ended after 8 Sets of a possible 24. The budget's "load" means the file, so this row has no verdict.
- **Run reads per table event** is the cost, in reads of the run, of an event that redraws the table's status, its small ledger and the room's dread, on the largest save of the played run, resumed. The screens read the run through the controller's `RunView`. When each read took a whole copy of the state (`state_copy()`, two per event), the same row measured a median of 889 us and a p99 of 1.9 ms on this machine (2026-11-25), so the threshold lies far between the two.
- **Resident memory, headless** is the process's working set with no window and no textures on a GPU, so it is a floor. The windowed figure is the one that answers the budget.
- **Villager decisions.** The report also has two rows for a villager's decision through the native ranking, blocking: an Expert whose ranking infers the deals, and a Hard villager with a liking. The budget is a p99 under 400 ms. They are not in this table, which was measured before the native search. A report made without the library marks them not measured.
- **Legal moves** is judged on the median, as the budget says. The p99 of 1.25 ms is over 1 ms.

The windowed rows have not been run on any machine. They are to be run first on a reference machine.
