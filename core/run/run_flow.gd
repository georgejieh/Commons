class_name RunFlow
extends RefCounted
## The run's states and the one table of moves between them. Any other move is refused
## with a reason code and changes nothing.

## The states a run can be in; TRANSITIONS says which lead to which.
enum State {
	RUN_START,
	SET_INTRO,
	BIDDING,
	ROUND_PLAY,
	ROUND_END,
	SET_END,
	SHOP,
	## Unreachable. It keeps its place because a save stores the phase as a number.
	EVENT,
	YEAR_END,
	RUN_END,
	REEDUCATION,
}
## Why move() refused; OK means it moved.
enum Reason { OK, ILLEGAL_TRANSITION }

## Allowed moves. Bidding loops on itself for a redeal. A round ends in bidding when the
## landlord lost, or in play when the seat is kept. Death can end the run wherever a meter
## moves. A boss Set whose risen villager holds the seat goes from intro straight to play.
const TRANSITIONS: Dictionary[State, Array] = {
	State.RUN_START: [State.SET_INTRO],
	State.SET_INTRO: [State.BIDDING, State.ROUND_PLAY],
	State.BIDDING: [State.BIDDING, State.ROUND_PLAY],
	State.ROUND_PLAY: [State.ROUND_END],
	State.ROUND_END: [State.BIDDING, State.ROUND_PLAY, State.SET_END, State.RUN_END],
	State.SET_END: [State.SHOP, State.REEDUCATION, State.RUN_END],
	State.SHOP: [State.SET_INTRO, State.YEAR_END, State.RUN_END],
	State.EVENT: [],
	State.YEAR_END: [State.SET_INTRO, State.RUN_END],
	State.REEDUCATION: [State.SET_INTRO, State.YEAR_END, State.RUN_END],
	State.RUN_END: [],
}

var _state: State


func _init(start: State = State.RUN_START) -> void:
	_state = start


## True when TRANSITIONS has a move from `from` to `to`.
static func allows(from: State, to: State) -> bool:
	return TRANSITIONS[from].has(to)


## The state the run is in now.
func state() -> State:
	return _state


## Moves to `to` if TRANSITIONS allows it; otherwise returns ILLEGAL_TRANSITION and
## changes nothing.
func move(to: State) -> Reason:
	if not allows(_state, to):
		return Reason.ILLEGAL_TRANSITION
	_state = to
	return Reason.OK
