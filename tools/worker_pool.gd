class_name WorkerPool
extends RefCounted
## Runs a tool's tasks on worker threads. Each worker calls `play_next`, which takes a task
## under the tool's own lock and runs it, until it returns false. The first task runs alone
## on the calling thread before any thread starts, because threads that first run the same
## script at once can crash the engine. With one job, every task runs on the calling thread.
## While workers run, the calling thread serves the villager rankings they ask for, since
## the native search library may be called from the main thread only.

## Milliseconds the calling thread waits between serving the workers' rankings.
const SERVE_STEP_MSEC: int = 1


## Runs the first task on this thread, then the rest on `jobs` threads, and returns when
## all of them finish.
static func run(play_next: Callable, jobs: int) -> void:
	if not play_next.call():
		return
	if jobs == 1:
		_drain(play_next)
		return
	var relay: NativeRelay = NativeRelay.new()
	PlayRanker.relay = relay
	var threads: Array[Thread] = []
	for _job: int in jobs:
		var thread: Thread = Thread.new()
		thread.start(_drain.bind(play_next))
		threads.append(thread)
	while threads.any(func(worker: Thread) -> bool: return worker.is_alive()):
		relay.step(PlayRanker.LIBRARY_CLASS)
		OS.delay_msec(SERVE_STEP_MSEC)
	for thread: Thread in threads:
		thread.wait_to_finish()
	PlayRanker.relay = null


static func _drain(play_next: Callable) -> void:
	while play_next.call():
		pass
