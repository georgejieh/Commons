# Development

How to set up, test and build Commons. The design of the code is in [ARCHITECTURE.md](ARCHITECTURE.md) and its rules are in [CODE_STANDARD.md](CODE_STANDARD.md).

## Setup

You need Godot 4.7.2 on your path as `godot`, Git LFS, Rust 1.100.1 for the native search library, and Python 3.10 or newer for the asset tools. `tools/test.sh` runs another binary when `GODOT_BIN` names one; the commands below call `godot` directly. An export also needs the Godot 4.7.2 export templates. The linters are `gdlint` and `gdformat` from gdtoolkit and `ruff`; install them from `requirements-dev.txt`, or have `uvx` available and the scripts fetch them.

```bash
git config core.hooksPath .githooks   # lint on commit, once per clone
bash tools/build_native.sh            # build the native search library, after every change to native/
godot --headless --path . --import    # import assets, once per clone
```

`tools/build_native.sh` builds the library in release for the system it runs on and copies it to `native/bin/`, where `native_search.gdextension` loads it from. On Linux, `--windows` also cross-builds the Windows library; it needs the `x86_64-pc-windows-gnu` Rust target and MinGW-w64. Without the library the game runs, logs an error that names the command, and its villagers play without searching.

Run every command below from the repository root, in Bash.

## Everyday commands

| Command | What it does |
| --- | --- |
| `bash tools/test.sh` | Runs every test, the layer check and a compile of every script. Reports go to `reports/` |
| `bash tools/test.sh -a res://tests/unit/test_scoring.gd` | Runs one suite or folder |
| `bash tools/lint.sh` | Lints and format-checks GDScript (`gdlint`, `gdformat`) and the Python tools (`ruff`) |
| `python -m pytest -q tools` | Tests the Python tools. Needs `pillow` and `pytest` |
| `godot --headless --path . --script res://tools/check_layers.gd` | Checks the `core/` layer rules alone |

`tools/test.sh` stops a run that passes `TEST_TIMEOUT` seconds (3600 by default) or prints more than `TEST_LOG_MAX` bytes (200 MB by default). Give any other long Godot run a time limit and an output cap of your own; a test that loops can fill a disk with its log.

The linter does not compile GDScript. Run a new script or its test before you commit it.

## Builds

```bash
mkdir -p build/windows
godot --headless --path . --export-release Windows build/windows/Commons.exe
python tools/pack_check.py build/windows/Commons.exe --list
```

`Linux` exports the same way to `build/linux/Commons.x86_64`. Build the native library for the target system first: the export copies it beside the binary (`search_gd.dll`, `libsearch_gd.so`), and a build needs that file to run. The game ships for Windows and Linux only. `pack_check.py` lists what a build packs and exits 1 if it holds anything that must not ship (tools, tests, documents, development add-ons, working files). CI runs it on every export.

The game starts the full eight-Year run. Launch it with `-- --demo` for the one-Year demo.

Releases are built by `.github/workflows/release.yml` from a `vX.Y.Z` tag on `main`. A pull request that changes packaging runs the same workflow without publishing.

## Playing the game through its UI

The playtest walk drives the real UI with real clicks and saves a screenshot of each step. It needs a window, so the usual way to run it is on a GitHub runner with a virtual display:

```bash
git tag playtest/<name> && git push origin playtest/<name>
gh run download <run id> -n playtest
```

The run fails on a step that goes wrong (`MISS`), a click that does nothing (`MISCLICK`), a hand that does not match the run, a resume that comes back different, a script error, or a save written outside the walk's own folder. It plays the demo, then the same walk with grayscale, reduced motion and the largest text size, then the tutorial.

The same walks run locally:

```bash
godot --path . --script res://tools/playtest.gd -- --demo --rounds 6 --out reports/playtest
godot --headless --path . --script res://tools/playtest.gd -- --tutorial --out reports/tutorial
```

| Option | Effect |
| --- | --- |
| `--demo` or `--tutorial` | Which walk to play. One is required |
| `--seed N` | With `--demo`, replays the runs of an earlier walk; the walk prints its seed on its first line |
| `--grayscale`, `--reduced-motion`, `--text-size 2` | Accessibility passes. Each works alone |
| `--profile NAME` | Gives the walk its own save folder, so two walks can run at once |

A headless walk checks every step but saves no pictures.

## Headless tools

Each tool is a script run with `godot --headless --path . --script res://tools/<name>.gd -- <options>`.

| Tool | What it does | Useful options |
| --- | --- | --- |
| `tournament.gd` | Plays seeded bot games between `easy`, `medium`, `hard` and `expert` and writes `reports/tournament.csv`. Exits 1 on an illegal action. Formats are in [TOURNAMENT_LOG.md](TOURNAMENT_LOG.md) | `--games 200 --a medium --b easy`, `--bidding`, `--seed N`, `--wild N`, `--big-bombs` |
| `ladder_report.gd` | Draws seeded debuff ladders from the real pool and writes the tier share per Set type and round | `--ladders 100000`, `--seed N` |
| `balance.gd` | Plays full runs with the collective, private and mixed strategies on the same seeds and writes `reports/balance.md` and two CSVs | `--runs 20 --jobs 4`, `--minutes M`, `--check` |
| `soak.gd` | Plays full runs, saving through the real save service and resuming at every Set's end, and writes `reports/soak.md`. Exits 1 on any fault | `--runs 100`, `--jobs J` |
| `perf_budget.gd` | Measures the performance budget and writes a report; the results kept in the repository are in [perf.md](perf.md) | `--out reports/perf_budget.md`, `--villager-deals N`, `--windowed-rows` without `--headless` |
| `search_strength.gd` | Plays an Expert against another tier, every seat deciding through the native ranking, and writes the Expert's win rate to `reports/search_strength.csv` | `--deals 100`, `--against medium\|hard\|expert`, `--wild N`, `--check N` |
| `search_styles.gd` | Plays villager styles, or one family's own config with `--family ID`, against Hard and writes a row each to `reports/search_styles.csv` | `--deals 20`, `--villager NAME\|all`, `--family ID`, `--tier TIER`, `--check N` |
| `search_fixtures.gd`, `native_search_bench.gd` | Record the rollouts the native library's tests replay, and time the library against GDScript on them. Options and the rest of the search tools are in [native/README.md](../native/README.md) | `--deals N`, `--seed N` |

A full run takes from seconds to several minutes, so give `balance.gd` and `soak.gd` a small `--runs` locally. The nightly workflow runs the full test suite, the soak and the balance check.

## Asset scripts

| Command | What it does |
| --- | --- |
| `python tools/art_cleanup.py IN_DIR OUT_DIR --size 512x512` | Trims, hardens alpha, resizes, quantizes to `art/palette.json` and normalizes outlines. Deterministic |
| `python tools/write_credits.py` | Rebuilds `data/credits/credits.json` from `LICENSE`, the art and sound manifests and [DEPENDENCIES.md](DEPENDENCIES.md). Run it after changing any of them; the Python tests fail while the file is behind |

## Saves, settings and logs

Tools and tests never touch a player's files. Anything run by a script keeps its saves, profile and settings under `user://tools/`, and a tool that plays a run takes a folder of its own there. The test run uses its own settings file, `user://test_run_settings.cfg`, started fresh each run.

A Godot run writes the engine log to `user://logs/commons.log` and keeps ten. Give a long tool run its own log so it does not rotate the game's logs out. On Windows:

```bash
godot --headless --log-file "$APPDATA/Godot/app_userdata/Commons/logs/tools/balance.log" --path . --script res://tools/balance.gd -- --runs 20
```

## Working on the code

- Work on a branch. `main` takes changes that pass `lint`, `test` and `export`.
- One concern per commit, with a short imperative subject and a body when the reason is not obvious.
- A change to the architecture updates [ARCHITECTURE.md](ARCHITECTURE.md) in the same commit. A decision with lasting consequences gets a record in [adr/](adr/).
- Binary assets go through Git LFS; check `.gitattributes` before adding a new type.
- Add-ons are vendored in `addons/` at a pinned version and listed in [DEPENDENCIES.md](DEPENDENCIES.md).
