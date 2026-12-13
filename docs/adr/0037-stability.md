# ADR 0037: Logs, an unclean exit, one game at a time, and stable saves

- Status: Accepted (2026-11-19). Revised 2026-12-03: threads share script only after one thread has run it. Revised 2026-11-25 and 2026-11-27: saves from a newer version or that cannot be read are kept, never deleted. Revised 2026-12-13: the part about `ExpertRunner` is superseded by [ADR 0050](0050-native-search.md); `WorkerPool` still plays its first task alone before it starts its threads.

## Context

The game needs file logs, a way to keep the last save when the game stops badly, a soak test of 100 full simulated runs, and a guard against two copies writing one save ([ADR 0022](0022-the-file-and-unofficial-builds.md) left that open). A crash handler inside the crashing process cannot be trusted to write, because the engine does not say what is safe in it and the state in memory may be the broken part.

## Decision

### Logs

- The engine's own file logging is on for every platform, writing `user://logs/commons.log` with `max_log_files` at 10 (`project.godot`). At each launch the engine copies the last log to a dated file and starts again. That bounds the number of files, not their size. There is no logger of the game's own.
- `GameLog` (`game/session/game_log.gd`) adds one line at start (version, whether the build is official, system, renderer, screen size), one line when a run starts, resumes or ends (seed and save schema), and one for each save or load that fails or falls back to the backup. Nothing is printed each frame or turn.
- The log holds no family name, no path outside the game's folder and nothing the player typed.

### An exit that was not clean

- On a normal launch the game writes `user://session.json` with its start time, rewrites a beat time every few seconds, and removes the file on a clean close (`game/session/session_file.gd`). A script cannot ask whether another process is running unless it started it, so a file that keeps being written is the sign of life.
- The game does not save from the crash notification. `SaveService` writes a temporary file, moves the save it replaces to a backup and renames the new one into place, and loading falls back to the backup, so stopping between any two steps leaves a save that loads.
- The next launch preserves. If the session file is there and unwritten for more than three beats, the last session did not close. Before anything loads or writes, `CrashKeep` (`game/session/crash_keep.gd`) copies the run save, its backup, the profile, the private ledger and the last session's log into `user://crashes/<time>/`, and keeps the newest five folders. The title shows one notice with a button that opens the folder. This covers a crash, a kill, a power cut and a frozen machine.

### One game at a time

- If the session file is still being written, this launch is a second copy. It shows a notice offering Quit (focused) and Open anyway, and loads and writes nothing until the player chooses. The notice keeps watching: if the file goes three beats unwritten, it closes and the launch continues as after an unclean exit.
- Open anyway exists because the test is a clock, which a stall or a changed system clock can fool.
- The session file is written only by a normal launch of the main scene. Tests, headless tools and the playtest never write or heed one.

### Saves from a newer version or that cannot be read

`SaveService` never deletes a save it cannot use. It applies to every file it writes: the run save, the profile, their backups and their temporary files.

- A file that parses as a save with a `schema_version` above this build's is from a newer version, not damaged. Before this build writes over its path or deletes it, the file is renamed beside it with `.newer_version` added (`run.json.newer_version`). Each path keeps one such file, the latest. If the rename fails the write is refused and the file stays.
- A file that is present but cut off, or fails its validator, is unreadable. It is renamed with `.unreadable` the same way. A backup that is older but whole is still replaced.
- Loading reports it. With a newer main file, a readable backup loads and the notice says the latest save is from a newer version and was kept (`save.newer_version`). With nothing readable, the status is `SaveLoad.Status.NEWER_VERSION` or unreadable, with its own notice. The title says the family's history could not be read and that runs played now start a new history.
- Nothing restores these files. To get a newer version's save back, delete the older build's file of that name and rename the aside to it. For a run save, also delete `private_ledger.txt`, which the older build rewrote ([ADR 0022](0022-the-file-and-unofficial-builds.md)).
- A whole file with a missing or wrong seal is tampered ([ADR 0022](0022-the-file-and-unofficial-builds.md)): it still loads. A save from the same schema written against other content still loads at its checkpoint ([ADR 0033](0033-saves-across-content-changes.md)). A save from an older schema migrates.

### Threads do not start together on script no thread has run

Godot 4.7.2 has a fault, [godotengine/godot#124010](https://github.com/godotengine/godot/issues/124010): a binary operator whose operands are not built-in types known at compile time (every `== null` and `!= null` on an object, and a `match` branch against a named constant) compiles to `OPCODE_OPERATOR`. That instruction fills in its resolved types and function the first time it runs, in bytecode all threads share. A thread that reads it half filled calls a function that is not written yet and crashes with signal 11. It is likeliest when several threads start together on script that has never run. A nightly balance run died this way within seconds of starting.

The rule is that one thread runs script before threads share it:

- `ExpertRunner` runs the first sample of a process alone on the thread that built the job, then spreads the rest. A lock keeps two searches from each running one alone. If the deadline cuts that sample short, the next search runs its first alone too, until one has run to its end.
- `WorkerPool` (`tools/worker_pool.gd`) plays its first task alone on the calling thread, then starts its threads. A tool gives it a function that takes one task. The balance harness and the soak use it.
- New code that hands one piece of script to several threads does the same.

This narrows the fault and does not close it: an operator the first run did not reach can still be filled by two threads at once. When a Godot release fixes the engine, both steps can go.

### The soak

`tools/soak.gd` plays 100 full runs headless and exits 1 on any fault. Each run is played to its end by the balance harness's drivers ([ADR 0027](0027-balance-harness.md)), with the three strategies and the stakes taken in turn and every unlock tier open. Each is saved through the real `SaveService` at every Set boundary into a folder of its own, loaded back and resumed, and the resumed run must be the same run, state for state. It counts refused commands, illegal bot actions, script and engine errors, save and load failures and mismatches after a resume, and writes `reports/soak.md` with the seeds of failed runs. The nightly workflow runs it.

## Consequences

- A player who reports a problem can send one folder.
- A crash before the session file is written leaves only the engine's log.
- The game writes one small file every few seconds while open. A second copy started while the first is stalled for more than three beats takes it for dead and opens, so the hole in ADR 0022 is narrowed, not closed.
- The folders under `user://crashes/` and the `.newer_version` and `.unreadable` files hold copies of saves. Putting one back by hand is the same act as restoring any old save.
- The notices are player-facing text and go through the string table.
- The game as shipped is exposed to the engine fault in kind, since its first Expert search sends threads through unrun script. None of 3,400 fresh starts of that search crashed on four processors. Machines with more processors were not measured.
- Rejected: saving from the engine's crash notification (it risks the save it protects); a logger of the game's own with a size cap; asking the system whether the other copy is alive (`OS.is_process_running` answers only for a child the game started, and process IDs are reused); refusing a second copy outright (wrong whenever the clock test is wrong); an operating-system file lock (no portable script API); a soak without saves (the balance harness already plays runs, and save and resume is where a long run's state goes wrong).
