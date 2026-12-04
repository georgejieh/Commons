class_name ExpertRunner
extends RefCounted
## Runs one Expert decision on the worker pool and enforces its deadline. Core stays free
## of threads and clocks (ADR 0009). At the deadline it decides on the samples finished:
## no sample starts after it, and one already running has the grace in the weights to
## finish before it is abandoned. decide() waits for the decision on the calling
## thread; start() returns at once, and is_finished() moves the decision on each time
## it is asked, so the game can poll it once a frame (ADR 0030). The first sample of the
## process runs alone, before any is spread (ADR 0037).

## Where a started decision stands: no decision, the policy's play being worked out,
## the samples running, or made.
enum Stage { IDLE, BUILDING, SEARCHING, DONE }

## Milliseconds finish() sleeps between asking whether the decision is made.
const WAIT_STEP_MSEC: int = 1

## Held while a sample runs alone, so two decisions never each run one at once. Godot
## keeps what an operator on untyped operands resolved to inside the script's bytecode,
## written the first time that line runs, and a thread that reads it half written
## crashes the engine (OPCODE_OPERATOR in gdscript_vm.cpp, 4.7.2). The samples are where
## the game sends several threads down the same lines at the same moment, so the lines
## a sample runs are run once on one thread first.
static var _alone: Mutex = Mutex.new()
## True once a sample has run alone to its end in this process. Guarded by _alone.
static var _ran_alone: bool = false

var _job: BotSearchJob
## Read by every worker, written only on the thread that runs the runner. Samples not yet
## started are skipped, and one already running finishes first.
var _expired: bool = false
## When no sample may start any more, in Time.get_ticks_usec(). Workers read it.
var _deadline: int = 0
## Expires a grace after the deadline. Workers read it between a rollout's steps.
var _stop: BotBudget = BotBudget.unlimited()
var _stage: Stage = Stage.IDLE
var _task: int = -1
var _group: int = -1
var _play: BotPlay = null
## Samples of this decision that ran before the rest were spread: its first, when it ran
## alone, or none. Written before the group starts; the workers read it.
var _ahead: int = 0


## Decides one play, waiting on this thread, and returns it. limit_usec is the deadline in
## microseconds; a decision with no choice to search, or no time left, gets the fallback.
func decide(
	view: SeatView,
	legal: Array[Pattern],
	table: BotTable,
	config: BotConfig,
	limit_usec: int,
) -> BotPlay:
	var deadline: int = Time.get_ticks_usec() + limit_usec
	_deadline = deadline
	_expired = false
	_ahead = 0
	_stop = _stop_after(limit_usec, config)
	_job = Bot.search_job(view, legal, table, config)
	if not _job.is_ready() or Time.get_ticks_usec() >= deadline:
		return _job.fallback
	_run_first_alone()
	WorkerThreadPool.wait_for_group_task_completion(_spread())
	return _job.best()


## The live game's searcher (ADR 0030): decides under the deadline in the config's weights.
func search(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> BotPlay:
	return decide(view, legal, table, config, config.weights.expert_deadline_usec)


## Starts a decision as decide() makes it, and returns at once. Even the policy's play,
## which the search starts from, is worked out on the pool. The inputs must not change
## until the decision is finished.
func start(
	view: SeatView,
	legal: Array[Pattern],
	table: BotTable,
	config: BotConfig,
	limit_usec: int,
) -> void:
	assert(_stage == Stage.IDLE or _stage == Stage.DONE, "A runner decides one play at a time")
	_deadline = Time.get_ticks_usec() + limit_usec
	_expired = false
	_stop = _stop_after(limit_usec, config)
	_play = null
	_job = null
	_ahead = 0
	_task = WorkerThreadPool.add_task(_build.bind(view, legal, table, config))
	_stage = Stage.BUILDING


## True once the decision start() began is made. Never waits: each call takes it as far
## as the pool has, and starts the samples once the policy's play is worked out.
func is_finished() -> bool:
	if _stage == Stage.BUILDING:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		if not _job.is_ready() or _past_deadline():
			_done(_job.fallback)
			return true
		_group = _spread()
		_stage = Stage.SEARCHING
	if _stage == Stage.SEARCHING:
		if not WorkerThreadPool.is_group_task_completed(_group):
			return false
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_done(_job.best())
	return _stage == Stage.DONE


## The play start() decided, once is_finished() is true; null before.
func play() -> BotPlay:
	return _play


## Lets no further sample start, for a decision nobody will take. One running finishes.
func stop() -> void:
	_expired = true


## Waits on this thread until the decision start() began is made.
func finish() -> void:
	while _stage != Stage.IDLE and not is_finished():
		OS.delay_msec(WAIT_STEP_MSEC)


## The samples the last decision had to run, none when it had no choice to search.
func sample_count() -> int:
	return _job.sample_count()


## How many samples of the last decision ran to the end; for tests.
func finished_samples() -> int:
	return _job.finished_samples()


func _build(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> void:
	_job = Bot.search_job(view, legal, table, config)
	if _job.is_ready():
		_run_first_alone()


## Runs the job's first sample here, alone, unless a sample has already run alone to its
## end in this process. Called once the job is built, before its samples are spread.
func _run_first_alone() -> void:
	_alone.lock()
	if not _ran_alone:
		_run_sample(0)
		_ahead = 1
		_ran_alone = _job.finished_samples() == 1
	_alone.unlock()


## Spreads the samples not yet run over the pool, and returns their group.
func _spread() -> int:
	return WorkerThreadPool.add_group_task(_run_later, _job.sample_count() - _ahead, _threads())


func _done(decided: BotPlay) -> void:
	_play = decided
	_stage = Stage.DONE


## The pool threads the samples are spread over: all but one, which is left to the thread
## that draws the table while a villager thinks. decide() keeps to the same count, so a
## tool that measures it measures what the game plays with.
static func _threads() -> int:
	return maxi(1, OS.get_processor_count() - 1)


## The budget that ends a running sample: the deadline and the weights' grace.
static func _stop_after(limit_usec: int, config: BotConfig) -> BotBudget:
	return BotBudget.new(limit_usec + config.weights.expert_grace_usec, Time.get_ticks_usec)


func _past_deadline() -> bool:
	return _expired or Time.get_ticks_usec() >= _deadline


## The group's worker: its index counts from the first sample not yet run.
func _run_later(index: int) -> void:
	_run_sample(index + _ahead)


func _run_sample(sample: int) -> void:
	if not _past_deadline():
		_job.run_sample(sample, _stop)
