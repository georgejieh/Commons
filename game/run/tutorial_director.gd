class_name TutorialDirector
extends RefCounted
## Walks the tutorial's steps. While a step waits for its action only that action is accepted;
## others are refused and pulse the prompt. An accepted action shows the step's follow-up until
## release() or the step's closing button. With no director, screens accept everything.

## Emitted when the step, phase or shown content changes, so the layer redraws.
signal changed
## Emitted when an action is refused, so the prompt pulses.
signal refused
## Emitted once the last step is done.
signal finished

## State of the current step: between steps, prompt showing, follow-up held until its
## closing action, or all steps done.
enum Phase { BETWEEN, PROMPT, UNTIL, DONE }

## Action name screens send when the player calls the landlord bid. This and the names
## below are the run's own actions; a button sends its own name.
const BID_CALL: String = "bid_call"
## Action name for the player's pass in the bidding.
const BID_PASS: String = "bid_pass"
## Action name for the player's play.
const PLAY: String = "play"
## Action name for the player's pass in a round.
const PASS: String = "pass"
## Action name for the player's declared need.
const NEED: String = "need"
## Value of what the run waits on before a screen has reported one.
const NOTHING: int = -1

var _script: TutorialScript
var _index: int = 0
var _phase: Phase = Phase.BETWEEN
## The step whose follow-up shows, or null before the first.
var _last: TutorialStep = null
## True while a follow-up stays until the player dismisses it; release() ends it.
var _held: bool = false
## True while a follow-up waits for the table to show the run's answer to the action.
var _unseen: bool = false
var _screen: String = ""
var _awaiting: int = NOTHING


func _init(script: TutorialScript = RunTutorial.SCRIPT) -> void:
	_script = script


## The current step, or null once every step is done.
func step() -> TutorialStep:
	return _script.steps[_index] if _index < _script.steps.size() else null


## Index of the current step; the step count once every step is done.
func index() -> int:
	return _index


## The current step's phase.
func phase() -> Phase:
	return _phase


## True while a shown follow-up waits for the player to dismiss it before the next prompt.
func is_held() -> bool:
	return _held and not _unseen


## Reports the shown screen and what the run waits on, once the screen has settled.
func ready(shown_screen: String, awaiting: int) -> void:
	_screen = shown_screen
	_awaiting = awaiting
	if awaiting != NOTHING:
		_unseen = false
	_evaluate()


## Reports that the table has shown the run's answer to the last action, so the follow-up
## may show.
func answered() -> void:
	if _unseen:
		_unseen = false
		changed.emit()


## String key of the line the slip shows: the prompt, the last follow-up, or "".
func line_key() -> String:
	match _phase:
		Phase.PROMPT:
			return step().prompt_key
		Phase.DONE:
			return ""
	return "" if _last == null or _unseen else _last.then_key


## Target to highlight on the shown screen, or "" for none.
func highlight() -> String:
	if _phase == Phase.UNTIL:
		return _last.until
	return _lit_by(step()) if _phase == Phase.PROMPT else ""


## Target the next prompt will highlight on the shown screen, or "" for none. A held
## follow-up already sits there, so the slip does not move when the prompt appears.
func coming() -> String:
	return _lit_by(step()) if _phase == Phase.BETWEEN and step() != null else ""


## The screen the slip belongs on, or "" for none.
func screen() -> String:
	if _phase == Phase.PROMPT:
		var current: TutorialStep = step()
		return current.via_screen if _screen == current.via_screen else current.screen
	return _screen


## String keys of every prompt and follow-up on a screen, in order, so the slip can use one
## width for all of them.
func line_keys(screen_id: String) -> PackedStringArray:
	var keys: PackedStringArray = []
	for script_step: TutorialStep in _script.steps:
		if script_step.screen == screen_id:
			for key: String in [script_step.prompt_key, script_step.then_key]:
				if not key.is_empty():
					keys.append(key)
	return keys


## Card IDs the current step asks the player to play, or empty.
func cards() -> PackedInt32Array:
	if _phase != Phase.PROMPT or step().action != TutorialStep.Action.PLAY:
		return PackedInt32Array()
	return step().cards


## Accepts `action` and returns true if it is the one the step asks for; otherwise refuses.
func attempt(action: String, detail: Variant = null) -> bool:
	var current: TutorialStep = step()
	if _phase == Phase.PROMPT:
		if not current.via.is_empty() and action == current.via and _screen == current.via_screen:
			return true
		if matches(current, action, detail):
			_accept(current)
			return true
	refused.emit()
	return false


## Reports a closing button press. It is never refused and ends a step waiting on it.
func note(action: String) -> void:
	if _phase == Phase.UNTIL and _last.until == action:
		_advance(false)


## Reports that the player dismissed the follow-up, so the next prompt may show.
func release() -> void:
	_held = false
	_unseen = false
	_evaluate()


## True when `action` and `detail` are exactly what `current` asks for.
static func matches(current: TutorialStep, action: String, detail: Variant) -> bool:
	match current.action:
		TutorialStep.Action.BID_CALL:
			return action == BID_CALL
		TutorialStep.Action.BID_PASS:
			return action == BID_PASS
		TutorialStep.Action.PASS:
			return action == PASS
		TutorialStep.Action.NEED:
			return action == NEED and detail is int and detail == current.need
		TutorialStep.Action.PLAY:
			return action == PLAY and _same_cards(detail, current.cards)
	var slot_fits: bool = current.slot < 0 or (detail is int and detail == current.slot)
	return action == current.button and slot_fits


static func _same_cards(detail: Variant, expected: PackedInt32Array) -> bool:
	if not detail is Array:
		return false
	var sent: Array = detail
	var given: Array = sent.duplicate()
	var wanted: Array = Array(expected)
	given.sort()
	wanted.sort()
	return given == wanted


## What `current` highlights on the shown screen: its route target, its target, or "".
func _lit_by(current: TutorialStep) -> String:
	if not current.via.is_empty() and _screen == current.via_screen:
		return current.via
	return current.highlight if _screen == current.screen else ""


func _accept(current: TutorialStep) -> void:
	_last = current
	# The table reports again once the answer has played; a button leaves the run
	# unchanged, so the earlier report still holds.
	if current.action != TutorialStep.Action.BUTTON:
		_awaiting = NOTHING
	if not current.until.is_empty():
		_phase = Phase.UNTIL
		changed.emit()
	else:
		_advance(true)


func _advance(hold: bool) -> void:
	_index += 1
	if _index >= _script.steps.size():
		_phase = Phase.DONE
		changed.emit()
		finished.emit()
		return
	_phase = Phase.BETWEEN
	_held = hold and _last != null and not _last.then_key.is_empty()
	# A button leaves the run unchanged; any other action is answered at the table.
	_unseen = _held and _last.action != TutorialStep.Action.BUTTON
	_evaluate()


func _evaluate() -> void:
	var current: TutorialStep = step()
	if current == null:
		return
	if _phase == Phase.BETWEEN and not _held and _due(current):
		_phase = Phase.PROMPT
	changed.emit()


## True when the shown screen and what the run waits on match the step.
func _due(current: TutorialStep) -> bool:
	if _awaiting == NOTHING:
		return false
	if _screen != current.screen and (current.via.is_empty() or _screen != current.via_screen):
		return false
	match current.action:
		TutorialStep.Action.BID_CALL, TutorialStep.Action.BID_PASS:
			return _awaiting == RunController.AWAIT_BID
		TutorialStep.Action.PLAY, TutorialStep.Action.PASS:
			return _awaiting == RunController.AWAIT_PLAY
		TutorialStep.Action.NEED:
			return _awaiting == RunController.AWAIT_NEED
	return true
