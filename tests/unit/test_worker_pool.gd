extends GdUnitTestSuite
## The tools' worker pool: the first task runs alone on the calling thread before any
## thread starts, and every task runs once whatever the job count.

const TASKS: int = 12
const JOBS: int = 3
## Long enough that a thread started during the first task would begin its own task inside it.
const TASK_MSEC: int = 5

var _lock: Mutex = Mutex.new()
var _taken: int = 0
var _began: PackedInt64Array = PackedInt64Array()
var _ended: PackedInt64Array = PackedInt64Array()
var _threads: PackedInt64Array = PackedInt64Array()


func before_test() -> void:
	_taken = 0
	for times: PackedInt64Array in [_began, _ended, _threads]:
		times.resize(TASKS)
		times.fill(0)


## Takes and runs the next task, as a tool's task function does; returns false when none are left.
func _play_next() -> bool:
	_lock.lock()
	var task: int = _taken
	_taken = mini(_taken + 1, TASKS)
	_lock.unlock()
	if task == TASKS:
		return false
	var began: int = Time.get_ticks_usec()
	# Timed: no other task may begin while the first is being played.
	OS.delay_msec(TASK_MSEC)
	_lock.lock()
	_began[task] = began
	_ended[task] = Time.get_ticks_usec()
	_threads[task] = OS.get_thread_caller_id()
	_lock.unlock()
	return true


func test_the_first_task_is_played_alone_on_the_calling_thread() -> void:
	WorkerPool.run(_play_next, JOBS)
	assert_int(_threads[0]).is_equal(OS.get_thread_caller_id())
	var earliest: int = _began[1]
	for task: int in range(1, TASKS):
		earliest = mini(earliest, _began[task])
	assert_int(earliest).is_greater_equal(_ended[0])


func test_the_rest_are_played_on_the_threads() -> void:
	WorkerPool.run(_play_next, JOBS)
	for task: int in range(1, TASKS):
		assert_int(_threads[task]).is_not_equal(OS.get_thread_caller_id())


func test_every_task_is_played_once_whatever_the_jobs() -> void:
	for jobs: int in [1, JOBS, TASKS * 2]:
		before_test()
		WorkerPool.run(_play_next, jobs)
		assert_int(_taken).is_equal(TASKS)
		for task: int in TASKS:
			assert_int(_ended[task]).is_greater(0)
