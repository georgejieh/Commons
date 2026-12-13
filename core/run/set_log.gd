class_name SetLog
extends RefCounted
## The current Set's events, in order, cleared when a Set starts. Each round is folded into
## the Set's summary as it ends, so a run resumed mid-Set keeps the earlier rounds' summary.

## Called with each event in order, so a view sees events across Set boundaries.
var on_add: Callable = Callable()

var _events: Array[RunEvent] = []
var _round_start: int = 0
## Count of events on_add has seen. Banking and meters append to events() directly, so those
## events reach on_add at the next add or flush.
var _flushed: int = 0


## Returns the live list of the Set's events so far; banking and meters append to it directly.
func events() -> Array[RunEvent]:
	return _events


## Appends `event` and passes it to on_add.
func add(event: RunEvent) -> void:
	_events.append(event)
	flush()


## Passes on_add every event it has not seen yet.
func flush() -> void:
	while _flushed < _events.size():
		_flushed += 1
		if on_add.is_valid():
			on_add.call(_events[_flushed - 1])


## Clears the log and starts a new summary for `set_number`.
func start_set(state: RunState, set_number: int) -> void:
	flush()
	_events.clear()
	_flushed = 0
	_round_start = 0
	state.summaries.append(SetSummary.new(set_number))


## Marks where a round's events begin, for end_round().
func start_round() -> void:
	_round_start = _events.size()


## Folds the round's events into the Set's summary and the run's observations.
func end_round(state: RunState, player: int) -> void:
	var round_events: Array[RunEvent] = _events.slice(_round_start)
	SummaryFold.fold_round(state.summaries[-1], round_events, player, state.table)
	ObservationFold.fold_round(state.observations, round_events, player, state.table)
