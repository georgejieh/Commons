class_name NativeRelay
extends RefCounted
## Runs rankings that worker threads ask for through the native library on the main thread,
## since the library may be called from that thread only. A worker's `rank` blocks while the
## main thread's `step` calls begin each ranking on a thread of the library's own and take
## it once finished, so rankings from several workers run at once.

const _BEGIN: StringName = &"begin_rank"
const _IS_RANKED: StringName = &"is_ranked"
const _TAKE: StringName = &"take_ranking"
const _ROOMS: StringName = &"last_rooms"

var _mutex: Mutex = Mutex.new()
var _asked: Array[RelayJob] = []
# Rankings begun and not yet taken; touched by the main thread only.
var _running: Array[RelayJob] = []


## Called on a worker thread: asks for a ranking with the library's `arguments` and returns
## the job once the main thread has filled in its results.
func rank(arguments: Array) -> RelayJob:
	var job: RelayJob = RelayJob.new(arguments)
	_mutex.lock()
	_asked.append(job)
	_mutex.unlock()
	job.done.wait()
	return job


## Called on the main thread: begins the rankings asked for since the last step and hands
## back those finished. `library` names the library's class.
func step(library: StringName) -> void:
	_mutex.lock()
	var asked: Array[RelayJob] = _asked.duplicate()
	_asked.clear()
	_mutex.unlock()
	for job: RelayJob in asked:
		job.native = ClassDB.instantiate(library)
		if job.native.callv(_BEGIN, job.arguments):
			_running.append(job)
		else:
			_hand_back(job, false)
	var still: Array[RelayJob] = []
	for job: RelayJob in _running:
		if job.native.call(_IS_RANKED):
			_hand_back(job, true)
		else:
			still.append(job)
	_running = still


func _hand_back(job: RelayJob, ranked: bool) -> void:
	if ranked:
		job.results = job.native.call(_TAKE)
		job.rooms = job.native.call(_ROOMS)
	job.native = null
	job.done.post()
