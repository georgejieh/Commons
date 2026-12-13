class_name VillagerRankings
extends RefCounted
## The ranking a controller runs for the villager its loop waits on. At most one belongs to
## the loop's current request. A ranking the loop no longer waits for is dropped unfinished:
## the library lets its thread end on its own.

var _ranker: PlayRanker = null
var _loop: RunLoop = null
var _request: SearchRequest = null


## Starts the ranking for the villager `loop` is waiting on, unless one already runs for that
## request.
func serve(loop: RunLoop) -> void:
	if _fits(loop):
		return
	let_go()
	_loop = loop
	_request = loop.search_request()
	_ranker = PlayRanker.new()
	_ranker.begin(_request)


## Returns the play for the request `loop` is waiting on, or null until it is known. A known
## play the loop no longer waits for is discarded. Never blocks.
func poll(loop: RunLoop) -> BotPlay:
	if _ranker == null or not _ranker.is_ranked():
		return null
	var fits: bool = _fits(loop)
	var play: BotPlay = _ranker.take()
	_clear()
	return play if fits else null


## Blocks until the play for `loop`'s current request is known and returns it; null when no
## ranking was begun for it.
func wait(loop: RunLoop) -> BotPlay:
	if not _fits(loop):
		return null
	return _taken()


## Drops the current ranking; its play is never used.
func let_go() -> void:
	_clear()


## Waits for a running ranking and keeps its play, for when nothing will poll it for a while.
func finish() -> void:
	if _ranker != null:
		_ranker.finish()


## Returns 1 while a ranking runs on the library's thread, else 0.
func running() -> int:
	return 1 if _ranker != null and _ranker.is_running() else 0


func _taken() -> BotPlay:
	var play: BotPlay = _ranker.take()
	_clear()
	return play


func _fits(loop: RunLoop) -> bool:
	return (
		_ranker != null
		and loop != null
		and loop == _loop
		and loop.awaiting() == RunLoop.Awaiting.VILLAGER_SEARCH
		and loop.search_request() == _request
	)


func _clear() -> void:
	_ranker = null
	_loop = null
	_request = null
