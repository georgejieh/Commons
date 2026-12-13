class_name ExpertRunner
extends RefCounted
## Runs one Expert decision on the worker pool and enforces its deadline. At the deadline
## it decides on the samples finished: none starts after it, and a running one gets the
## grace from the weights to finish. decide() blocks; start() returns at once and the
## caller polls is_finished(). The process's first sample runs alone before any are spread.

## Where a started decision stands: no decision, the policy's play being computed, the
## samples running, or made.
enum Stage { IDLE, BUILDING, SEARCHING, DONE }

## Milliseconds finish() sleeps between checks that the decision is made.
const WAIT_STEP_MSEC: int = 1

# Held while a sample runs alone. Godot caches the resolved operator for untyped operands in
# the script's bytecode the first time a line runs, and a thread reading it half written
# crashes the engine (OPCODE_OPERATOR in gdscript_vm.cpp, 4.7.2). Running the first sample
# on one thread first fills that cache before several threads run the same lines.
static var _alone: Mutex = Mutex.new()
# True once a sample has run alone to its end in this process. Guarded by _alone.
static var _ran_alone: bool = false

var _job: BotSearchJob
# Read by every worker, written only on the runner's thread. Unstarted samples are skipped.
var _expired: bool = false
# Time after which no sample may start, in Time.get_ticks_usec(). Workers read it.
var _deadline: int = 0
# Expires a grace period after the deadline. Workers read it between a rollout's steps.
var _stop: BotBudget = BotBudget.unlimited()
var _stage: Stage = Stage.IDLE
var _task: int = -1
var _group: int = -1
var _play: BotPlay = null
# Samples run before the rest were spread: 1 if the first ran alone, else 0. Written before
# the group starts; workers read it.
var _ahead: int = 0


## Decides one play, blocking this thread, and returns it. `limit_usec` is the deadline in
## microseconds; with nothing to search or no time left it returns the fallback.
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


## Decides one play under the deadline in the config's weights, as the live game does.
func search(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> BotPlay:
	return decide(view, legal, table, config, config.weights.expert_deadline_usec)


## Starts a decision like decide() but returns at once; even the policy's play is computed
## on the pool. The inputs must not change until the decision is finished.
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


## True once the decision begun by start() is made. Never blocks: each call advances the
## decision as far as the pool allows, starting the samples once the policy's play is known.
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


## The play decided after start(); null until is_finished() is true.
func play() -> BotPlay:
	return _play


## Stops further samples from starting, for a decision nobody will use. Running ones finish.
func stop() -> void:
	_expired = true


## Blocks this thread until the decision begun by start() is made.
func finish() -> void:
	while _stage != Stage.IDLE and not is_finished():
		OS.delay_msec(WAIT_STEP_MSEC)


## Number of samples the last decision had to run; 0 when it had nothing to search.
func sample_count() -> int:
	return _job.sample_count()


## Number of samples of the last decision that ran to the end. For tests.
func finished_samples() -> int:
	return _job.finished_samples()


func _build(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> void:
	_job = Bot.search_job(view, legal, table, config)
	if _job.is_ready():
		_run_first_alone()


# Runs the job's first sample on this thread, unless one has already run alone in this
# process. Called once the job is built, before its samples are spread.
func _run_first_alone() -> void:
	_alone.lock()
	if not _ran_alone:
		_run_sample(0)
		_ahead = 1
		_ran_alone = _job.finished_samples() == 1
	_alone.unlock()


# Spreads the samples not yet run over the pool and returns their group id.
func _spread() -> int:
	return WorkerThreadPool.add_group_task(_run_later, _job.sample_count() - _ahead, _threads())


func _done(decided: BotPlay) -> void:
	_play = decided
	_stage = Stage.DONE


# Pool threads used for the samples: all but one, which stays free for the thread that
# draws the table.
static func _threads() -> int:
	return maxi(1, OS.get_processor_count() - 1)


# Budget that ends a running sample: the deadline plus the weights' grace.
static func _stop_after(limit_usec: int, config: BotConfig) -> BotBudget:
	return BotBudget.new(limit_usec + config.weights.expert_grace_usec, Time.get_ticks_usec)


func _past_deadline() -> bool:
	return _expired or Time.get_ticks_usec() >= _deadline


# Group worker; `index` counts from the first sample not yet run.
func _run_later(index: int) -> void:
	_run_sample(index + _ahead)


func _run_sample(sample: int) -> void:
	if not _past_deadline():
		_job.run_sample(sample, _stop)
