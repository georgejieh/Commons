class_name Bidding
extends RefCounted
## Call-and-grab bidding. Seats call in turn until one calls; each other seat that has not
## passed may then grab once, and each grab multiplies the stake. A grabbed caller may grab
## back once. The last seat to claim is the landlord; if everyone passes, the hand is
## redealt.

## Bidding phase: CALLING until a seat calls, GRABBING while the others may grab, and DONE
## once a landlord is settled or everyone has passed.
enum Phase { CALLING, GRABBING, DONE }
## Result of act(): OK when the action was taken, else why it was refused.
enum Reason { OK, OUT_OF_TURN, FINISHED }

## Base stake and grab multiplier used unless others are given.
const DEFAULT_PARAMS: BidParams = preload("res://data/rules/default_bid.tres")

var _params: BidParams
var _phase: Phase = Phase.CALLING
var _seat: int
var _landlord: int = Seats.NONE
var _stake: int
var _pending: Array[int] = []
var _decided: int = 0
var _caller: int = Seats.NONE
# True once the caller has had, or is having, the chance to grab the seat back.
var _caller_asked: bool = false


func _init(first_seat: int, params: BidParams = DEFAULT_PARAMS) -> void:
	_params = params
	_seat = first_seat
	_stake = params.base_stake


## Returns the current phase.
func phase() -> Phase:
	return _phase


## Returns the seat that must act, or Seats.NONE once bidding is over.
func seat_to_act() -> int:
	return Seats.NONE if _phase == Phase.DONE else _seat


## Returns the seat holding the claim so far (the landlord once DONE), or Seats.NONE before
## any call.
func landlord() -> int:
	return _landlord


## Returns the stake so far: the base stake times the grab multiplier for each grab.
func stake() -> int:
	return _stake


## Returns true when everyone passed and the hand must be redealt.
func needs_redeal() -> bool:
	return _phase == Phase.DONE and _landlord == Seats.NONE


## Returns true when no seat decides after this one, unless a call opens the grabbing or
## a grab gives the caller the last word.
func is_last_to_act() -> bool:
	if _phase == Phase.CALLING:
		return _decided == Seats.COUNT - 1
	return _pending.is_empty() and (_caller_asked or _landlord == _caller)


## Takes `seat`'s action: `claim` means call while calling and grab while grabbing; false
## is a pass. Returns why it was refused, or OK.
func act(seat: int, claim: bool) -> Reason:
	if _phase == Phase.DONE:
		return Reason.FINISHED
	if seat != _seat:
		return Reason.OUT_OF_TURN
	if _phase == Phase.CALLING:
		_act_calling(claim)
	else:
		_act_grabbing(claim)
	return Reason.OK


func _act_calling(claim: bool) -> void:
	_decided += 1
	if claim:
		_landlord = _seat
		_caller = _seat
		var next_seat: int = Seats.next(_seat)
		for _left: int in Seats.COUNT - _decided:
			_pending.append(next_seat)
			next_seat = Seats.next(next_seat)
		_phase = Phase.GRABBING
		_advance_grabs()
	elif _decided == Seats.COUNT:
		_phase = Phase.DONE
	else:
		_seat = Seats.next(_seat)


func _act_grabbing(claim: bool) -> void:
	if claim:
		_landlord = _seat
		_stake *= _params.grab_multiplier
	_advance_grabs()


func _advance_grabs() -> void:
	if not _pending.is_empty():
		_seat = _pending.pop_front()
	elif _landlord != _caller and not _caller_asked:
		_caller_asked = true
		_seat = _caller
	else:
		_phase = Phase.DONE
