class_name VillagerSearches
extends RefCounted
## Villager searches a controller runs on the worker pool while its loop waits for a play.
## At most one belongs to the loop's current request. A search abandoned while running is
## kept until its samples finish, then discarded, so no worker outlives its runner.

var _runner: ExpertRunner = null
var _loop: RunLoop = null
var _request: SearchRequest = null
var _stale: Array[ExpertRunner] = []


## Starts the search for the villager `loop` is waiting on, unless one already runs for
## that request.
func serve(loop: RunLoop) -> void:
	if _fits(loop):
		return
	let_go()
	_loop = loop
	_request = loop.search_request()
	_runner = ExpertRunner.new()
	var config: BotConfig = _request.config
	var limit: int = config.weights.expert_deadline_usec
	_runner.start(_request.view, _request.legal, _request.table, config, limit)


## Returns the play for the request `loop` is waiting on, or null until its search is
## finished. A finished search the loop no longer waits for is discarded. Never blocks.
func poll(loop: RunLoop) -> BotPlay:
	_drop_finished()
	if _runner == null or not _runner.is_finished():
		return null
	var fits: bool = _fits(loop)
	var play: BotPlay = _runner.play()
	_clear()
	return play if fits else null


## Blocks until the search for `loop`'s current request finishes and returns its play; null
## when no search runs for it.
func wait(loop: RunLoop) -> BotPlay:
	if not _fits(loop):
		return null
	_runner.finish()
	return poll(loop)


## Abandons the current search: it starts no more samples, is kept until it finishes, and
## its play is never used.
func let_go() -> void:
	if _runner != null:
		_runner.stop()
		_stale.append(_runner)
	_clear()


## Abandons every search and blocks until each finishes, for when nothing will poll them.
func wait_all() -> void:
	let_go()
	for runner: ExpertRunner in _stale:
		runner.finish()
	_stale.clear()


## Number of searches not yet finished and discarded, including the current one.
func running() -> int:
	return _stale.size() + (0 if _runner == null else 1)


func _fits(loop: RunLoop) -> bool:
	return (
		_runner != null
		and loop != null
		and loop == _loop
		and loop.awaiting() == RunLoop.Awaiting.VILLAGER_SEARCH
		and loop.search_request() == _request
	)


func _drop_finished() -> void:
	var kept: Array[ExpertRunner] = []
	for runner: ExpertRunner in _stale:
		if not runner.is_finished():
			kept.append(runner)
	_stale = kept


func _clear() -> void:
	_runner = null
	_loop = null
	_request = null
