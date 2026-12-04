class_name WorkerPool
extends RefCounted
## Runs a tool's tasks on worker threads, as the balance harness and the soak do: each
## worker calls play_next, which takes a task under the tool's own lock and plays it,
## until it returns false for none left. The first task is played alone, on the calling
## thread, before any thread starts: threads that start together on script no thread has
## run yet can crash the engine (ADR 0037), and what the first task runs has then been
## run. With one job every task runs on the calling thread. Development only; tools/
## never ships.


## Plays the first task here, then the rest on jobs threads at once, and returns when
## every one has returned.
static func run(play_next: Callable, jobs: int) -> void:
	if not play_next.call():
		return
	if jobs == 1:
		_drain(play_next)
		return
	var threads: Array[Thread] = []
	for _job: int in jobs:
		var thread: Thread = Thread.new()
		thread.start(_drain.bind(play_next))
		threads.append(thread)
	for thread: Thread in threads:
		thread.wait_to_finish()


static func _drain(play_next: Callable) -> void:
	while play_next.call():
		pass
