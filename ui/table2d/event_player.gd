class_name EventPlayer
extends Node
## Plays the run's events from a queue, one per step, so each bot play is visible. Views
## connect to `played` and read the run only once the queue is empty. A villager's play is
## announced first (`winding`), and a finished round is cleared (`closing`) before the next
## deal plays.

## Emitted when an event's turn comes; views render it and read the run only when the
## queue is empty.
signal played(event: RunEvent)
## A seat other than the player's is about to play this event, `wind` seconds from now.
signal winding(event: RunEvent)
## Emitted when an event joins the queue, before it plays.
signal queued
## A finished round is about to be cleared for the next deal, which waits for any hold
## this asks for.
signal closing
## Emitted when the queue is empty and every hold has passed; views read the run's end
## state then.
signal drained

## Seconds between events.
var step: float = 0.55
## Seconds to wait after an event of a given run type, overriding `step`.
var holds: Dictionary[int, float] = {}
## Seconds after a play before its score is counted, or negative to use `step`.
var play_wait: float = -1.0
## Seconds a villager's play waits after it is announced; zero plays it immediately.
var wind: float = 0.0
## True while flush() runs the queue: views should skip animations.
var flushing: bool = false
## Pauses the queue during a hit-stop.
var motion: TableMotion = null
## Pauses the queue while it returns true, such as while a scored play is animated.
var waits_on: Callable = Callable()
## Holds events back while it returns true, without pausing the clock; used for moments
## that wait for the player, such as ResultBanner. The queue does not drain meanwhile.
var waits_for: Callable = Callable()

var _queue: Array[RunEvent] = []
var _wait: float = 0.0
## True when the last event asked for a hold; `drained` waits for it to pass.
var _held: bool = false
var _draining: bool = false
## True once the event at the head of the queue has been announced (`winding`).
var _wound: bool = false
## True from a round's end until the next deal or the Quota's end.
var _round_over: bool = false


## Adds `event` to the end of the queue and emits `queued`.
func push(event: RunEvent) -> void:
	_queue.append(event)
	queued.emit()


## True when nothing is queued and no hold is still running.
func is_idle() -> bool:
	return _queue.is_empty() and not _draining


## True while a deal is still queued: the run has the next hand but the table still shows
## the previous round.
func deal_waiting() -> bool:
	for event: RunEvent in _queue:
		if event.type == RunEvent.Type.DEALT or event.type == RunEvent.Type.SET_STARTED:
			return true
	return false


## First queued event of `type` before the next deal, or null. These are events of the
## round on screen that the table has not played yet.
func queued_before_deal(type: RunEvent.Type) -> RunEvent:
	for event: RunEvent in _queue:
		if event.type == RunEvent.Type.DEALT or event.type == RunEvent.Type.SET_STARTED:
			return null
		if event.type == type:
			return event
	return null


## The queued events before the next deal, in order: those the round on screen has yet to
## play.
func queued_in_round() -> Array[RunEvent]:
	var found: Array[RunEvent] = []
	for event: RunEvent in _queue:
		if event.type == RunEvent.Type.DEALT or event.type == RunEvent.Type.SET_STARTED:
			break
		found.append(event)
	return found


## The event that plays next, or null when nothing is queued.
func next_event() -> RunEvent:
	return null if _queue.is_empty() else _queue[0]


## Plays every queued event now, for tests and skipping.
func flush() -> void:
	flushing = true
	while not _queue.is_empty():
		played.emit(_queue.pop_front())
	flushing = false
	_round_over = false
	_wait = 0.0
	_wound = false
	_held = false
	_draining = false
	drained.emit()


## Holds the queue for at least `seconds` from now.
func hold(seconds: float) -> void:
	_wait = maxf(_wait, seconds)
	_held = true


## Ends the current hold: the queue resumes after `seconds`, discarding any longer wait.
func go_on_after(seconds: float) -> void:
	if is_idle():
		return
	_wait = seconds
	_held = true


func _process(delta: float) -> void:
	if _queue.is_empty() and not _draining:
		return
	if motion != null and motion.is_stopped():
		return
	if waits_on.is_valid() and bool(waits_on.call()):
		return
	_wait -= delta
	while _wait <= 0.0 and not _queue.is_empty() and not _stands():
		if _round_over and _queue[0].type == RunEvent.Type.DEALT:
			_round_over = false
			_wait = 0.0
			closing.emit()
			if _wait > 0.0:
				break
		if not _wound and _winds(_queue[0]):
			_wound = true
			winding.emit(_queue[0])
			_wait = wind
			break
		_wound = false
		var event: RunEvent = _queue.pop_front()
		# A handler may call hold(), so every wait below only lengthens it.
		_wait = 0.0
		_held = false
		played.emit(event)
		if _shows(event):
			_wait = maxf(_wait, _step_for(event))
		if holds.has(event.type):
			_wait = maxf(_wait, holds[event.type])
		if _ends_round(event):
			_wait = maxf(_wait, UiMotion.PRESETS.round_end_hold)
			_round_over = true
		elif event.type == RunEvent.Type.SET_ENDED:
			_round_over = false
	if _stands():
		_draining = true
		return
	if not _queue.is_empty():
		return
	# A running hold finishes before the table moves on.
	_draining = _held and _wait > 0.0
	if not _draining:
		_held = false
		# Nothing is left to space out, so the player's next play shows at once.
		_wait = 0.0
		drained.emit()


## True while a moment is waiting for the player to dismiss it.
func _stands() -> bool:
	return waits_for.is_valid() and bool(waits_for.call())


## Seconds to wait after `event`; a card play uses `play_wait` when it is set.
func _step_for(event: RunEvent) -> float:
	var played_cards: bool = (
		event.round_event != null and event.round_event.type == RoundEvent.Type.PLAYED
	)
	return play_wait if played_cards and play_wait >= 0.0 else step


## True for another seat's card play, which is announced before it plays.
func _winds(event: RunEvent) -> bool:
	if wind <= 0.0 or event.round_event == null:
		return false
	return (
		event.round_event.type == RoundEvent.Type.PLAYED and event.round_event.seat != Seats.PLAYER
	)


func _ends_round(event: RunEvent) -> bool:
	return event.round_event != null and event.round_event.type == RoundEvent.Type.ROUND_ENDED


## True for bids, plays, passes and trick ends, which take a step; other events do not.
func _shows(event: RunEvent) -> bool:
	if event.type != RunEvent.Type.ROUND:
		return event.type in [RunEvent.Type.BID, RunEvent.Type.LANDLORD_CHOSEN]
	return (
		event.round_event.type
		in [RoundEvent.Type.PLAYED, RoundEvent.Type.PASSED, RoundEvent.Type.TRICK_WON]
	)
