class_name EventPlayer
extends Node
## Plays the run's events one at a time, a step apart, so each bot play can be seen.
## One command can produce a whole trick of events; the queue spaces them out. Views
## connect to played and read the run only once the queue is empty. A villager's play is
## announced a beat before it happens (winding), so the eye is on the seat first. A round
## that has ended is put away before the next deal plays (closing): the run deals the next
## hand the moment the last is settled, but the table shows it only once the round is gone.

## Emitted as each event's turn comes; views render the event, and read the run only once the queue
## is empty.
signal played(event: RunEvent)
## A seat other than the player's is about to play this event, wind seconds from now.
signal winding(event: RunEvent)
## Emitted when an event joins the queue, so a view can react before it plays.
signal queued
## A finished round is about to give way to the next deal, which waits for any hold this
## asks for.
signal closing
## Emitted when the queue has emptied and every hold has passed; views read the run's end state
## then.
signal drained

## Seconds between events.
var step: float = 0.55
## Seconds to wait after an event of a run type, where that differs from a step.
var holds: Dictionary[int, float] = {}
## Seconds after a play before its score is counted, or negative to use a full step.
var play_wait: float = -1.0
## Seconds a villager's play waits after it is announced; zero plays it at once.
var wind: float = 0.0
## True while flush() plays the queue at once: nothing should be acted out.
var flushing: bool = false
## Holds the queue still during a hit-stop.
var motion: TableMotion = null
## Holds the queue still while it returns true, as while a scored play is acted out: the
## next seat's play waits for the sequence to finish or be hurried.
var waits_on: Callable = Callable()
## Holds the queue's events while it returns true, though not its clock: a moment that
## stands until the player lets it go, as the round's result does (ResultBanner). Nothing
## plays, and the queue does not drain, until then.
var waits_for: Callable = Callable()

var _queue: Array[RunEvent] = []
var _wait: float = 0.0
## True when the last event asked for a hold: drained then waits for it to pass.
var _held: bool = false
var _draining: bool = false
## True once the event at the head of the queue has been announced.
var _wound: bool = false
## True from a round's end until the deal after it, or the Quota's end.
var _round_over: bool = false


## Joins event to the end of the queue, to play a step after those before it, and emits queued.
func push(event: RunEvent) -> void:
	_queue.append(event)
	queued.emit()


## True when nothing is queued and no moment is still playing out.
func is_idle() -> bool:
	return _queue.is_empty() and not _draining


## True while a deal still waits in the queue: the run already holds the next hand, and
## the table still shows the round before it.
func deal_waiting() -> bool:
	for event: RunEvent in _queue:
		if event.type == RunEvent.Type.DEALT or event.type == RunEvent.Type.SET_STARTED:
			return true
	return false


## The first queued event of type before the next deal, or null: what the round being
## shown settled, which the run logged with it and the table has not played yet.
func queued_before_deal(type: RunEvent.Type) -> RunEvent:
	for event: RunEvent in _queue:
		if event.type == RunEvent.Type.DEALT or event.type == RunEvent.Type.SET_STARTED:
			return null
		if event.type == type:
			return event
	return null


## The queued events before the next deal, in order: what the round being shown has yet to
## play, which the run already holds.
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


## Keeps the queue still for at least this long from now, while a moment plays out.
func hold(seconds: float) -> void:
	_wait = maxf(_wait, seconds)
	_held = true


## The moment the queue stood for has been let go: it plays on after seconds, whatever was
## left of its holds, which were for reading what the player has now read.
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
		# A handler may hold the queue, so every wait below only ever lengthens it.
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
	# A moment still playing out finishes before the table moves on.
	_draining = _held and _wait > 0.0
	if not _draining:
		_held = false
		# Nothing is left to space out, so the next event, the player's own play, shows
		# at once.
		_wait = 0.0
		drained.emit()


## True while a moment stands for the player to let it go.
func _stands() -> bool:
	return waits_for.is_valid() and bool(waits_for.call())


## A play waits only until its cards land when its score is counted next.
func _step_for(event: RunEvent) -> float:
	var played_cards: bool = (
		event.round_event != null and event.round_event.type == RoundEvent.Type.PLAYED
	)
	return play_wait if played_cards and play_wait >= 0.0 else step


## Only another seat's play of cards is wound up.
func _winds(event: RunEvent) -> bool:
	if wind <= 0.0 or event.round_event == null:
		return false
	return (
		event.round_event.type == RoundEvent.Type.PLAYED and event.round_event.seat != Seats.PLAYER
	)


func _ends_round(event: RunEvent) -> bool:
	return event.round_event != null and event.round_event.type == RoundEvent.Type.ROUND_ENDED


## Only bids, plays, passes and trick ends take a step; bookkeeping goes at once.
func _shows(event: RunEvent) -> bool:
	if event.type != RunEvent.Type.ROUND:
		return event.type in [RunEvent.Type.BID, RunEvent.Type.LANDLORD_CHOSEN]
	return (
		event.round_event.type
		in [RoundEvent.Type.PLAYED, RoundEvent.Type.PASSED, RoundEvent.Type.TRICK_WON]
	)
