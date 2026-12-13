class_name PerfLimits
extends RefCounted
## Thresholds and default sample sizes of the performance budget tool, with the wording of
## each row's budget column.

const CLASSIFY_MAX_USEC: float = 50.0
const MOVEGEN_MEDIAN_MAX_USEC: float = 1000.0
const BOT_MEDIAN_MAX_MS: float = 30.0
const BOT_P99_MAX_MS: float = 100.0
## A villager decision through the native ranking, made blocking.
const VILLAGER_P99_MAX_MS: float = 400.0
## One frame at 60 fps is 16.67 ms; the budget says 16.6. A vsynced frame clock lands a few
## tenths of a millisecond either side of the refresh, so the verdict allows some slack.
const FRAME_MAX_MS: float = 16.6
const FRAME_SLACK_MS: float = 0.5
const SAVE_MAX_BYTES: int = 64 * 1024
const SAVE_TIME_MAX_MS: float = 50.0
const MEMORY_MAX_BYTES: int = 512 * 1024 * 1024
const STARTUP_MAX_MS: float = 5000.0
## Maximum p99 cost of the reads the screens make of the run on one table event. It sits far
## above the view's few microseconds and far below the 1.9 ms that two full copies of a late
## run's state cost, so a return to copying would show.
const EVENT_READS_MAX_USEC: float = 200.0

const DEFAULT_SEED: int = 0
## Random hands timed for classification and for move generation.
const DEFAULT_HANDS: int = 20000
const DEFAULT_MOVEGEN_HANDS: int = 2000
## Seeded deals each of Easy, Medium and Hard plays, with all three seats at that tier.
const DEFAULT_BOT_DEALS: int = 60
## Seeded deals each villager row plays, with all three seats that villager.
const DEFAULT_VILLAGER_DEALS: int = 20
## Sets (Quotas) a run plays before its save is measured, and the number of timed saves and
## loads.
const DEFAULT_SAVE_SETS: int = 8
const DEFAULT_SAVE_REPS: int = 40
## With fewer timed repetitions than this, the save and load times are not judged.
const MIN_SAVE_REPS: int = 20
const DEFAULT_FRAME_SECONDS: float = 40.0

const DEFAULT_OUT: String = "reports/perf_budget.md"
## The tool's sandbox folder name (see WalkProfile), where its run saves while it plays.
const SAVE_BASE: String = "perf_budget"


## Returns the budget column text of the villager rows.
static func villager_budget() -> String:
	return "p99 under %.0f ms, ranked blocking" % VILLAGER_P99_MAX_MS


## Returns the budget column text of the save size row.
static func save_size_budget() -> String:
	@warning_ignore("integer_division")
	return "under %d KB" % (SAVE_MAX_BYTES / 1024)


## Returns the budget column text of the save and load time rows.
static func save_time_budget() -> String:
	return "under %.0f ms" % SAVE_TIME_MAX_MS


## Returns the budget column text of the resume row. Resume is reported, not judged; the save
## time budget covers the file alone.
static func resume_budget() -> String:
	return "none (the %.0f ms is for the file)" % SAVE_TIME_MAX_MS


## Returns the budget column text of the table-event reads row.
static func event_reads_budget() -> String:
	return "p99 under %.0f us" % EVENT_READS_MAX_USEC


## Returns the budget column text of the startup row.
static func startup_budget() -> String:
	return "under %.0f s" % (STARTUP_MAX_MS / 1000.0)


## Returns the budget column text of the frame time row.
static func frame_budget() -> String:
	return "under %.1f ms (60 fps)" % FRAME_MAX_MS


## Returns the budget column text of the memory rows.
static func memory_budget() -> String:
	return "under %s resident" % PerfMemory.megabytes(MEMORY_MAX_BYTES)
