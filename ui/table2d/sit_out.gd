class_name SitOut
extends RefCounted
## Lets the player sit out a trick. When their only legal move is a pass, a Sit out button
## appears beside Pass. Pressing it passes for them for the rest of the trick while
## villagers play faster. Legal moves are rechecked each turn because rank order can change
## mid-trick; as soon as any play is legal, sitting out stops. It ends with the trick and is
## not offered during the arrival. Each pass is sent as the Pass button's own command.

## Emitted when sitting out starts or ends, so the table's pace is re-read.
signal pace_changed

var _controller: RunController
var _actions: ActionBar
var _player: EventPlayer
## True while the arrival plays, when sitting out is never offered.
var _blocked: Callable = Callable()
var _active: bool = false


## Connects sitting out to the run, action bar, commands' prompt and event queue. `blocked`
## returns true while the arrival is playing.
func setup(
	controller: RunController,
	actions: ActionBar,
	commands: TableCommands,
	player: EventPlayer,
	blocked: Callable
) -> void:
	_controller = controller
	_actions = actions
	_player = player
	_blocked = blocked
	commands.sit_out_prompt = _prompt
	actions.sit_out.pressed.connect(_on_pressed)
	player.queued.connect(_offer)
	player.drained.connect(_on_drained)
	player.played.connect(_on_played)
	_offer()


## Returns true from the Sit out press until the trick ends or a play becomes legal.
func is_active() -> bool:
	return _active


## Returns the factor the table's step is multiplied by: faster while sitting out.
func pace() -> float:
	return UiMotion.PRESETS.sit_out_scale if _active else 1.0


## Returns true when the player may sit out now: their turn to follow, only a pass is
## legal, and the arrival is not playing.
func offered() -> bool:
	if _active or not _my_turn() or not _controller.table.pass_refusal().is_empty():
		return false
	if _blocked.is_valid() and bool(_blocked.call()):
		return false
	return _following() and _controller.table.legal_moves().is_empty()


func _on_pressed() -> void:
	if not offered():
		return
	_set_active(true)
	_pass()


## On each of the player's turns while sitting out: passes again if still nothing is legal,
## otherwise gives the turn back. A drain on another seat's turn is ignored.
func _on_drained() -> void:
	if _active:
		if not _my_turn():
			return
		if not _following() or not _controller.table.legal_moves().is_empty():
			_set_active(false)
		else:
			_pass()
			return
	_offer()


## Ends sitting out when the trick or round ends or a new deal starts.
func _on_played(event: RunEvent) -> void:
	if not _active:
		return
	var ends: bool = event.type in [RunEvent.Type.DEALT, RunEvent.Type.SET_STARTED]
	if event.type == RunEvent.Type.ROUND:
		var kind: RoundEvent.Type = event.round_event.type
		ends = kind == RoundEvent.Type.TRICK_WON or kind == RoundEvent.Type.ROUND_ENDED
	if ends:
		_set_active(false)


## Sends the same command as a click on the Pass button.
func _pass() -> void:
	_actions.pass_turn.pressed.emit()


## Shows the Sit out button while it is offered or active.
func _offer() -> void:
	_actions.show_sit_out(offered() or _active)


func _set_active(on: bool) -> void:
	if on == _active:
		return
	_active = on
	_actions.show_sitting_out(on)
	pace_changed.emit()
	_offer()


func _my_turn() -> bool:
	return _player.is_idle() and _controller.awaiting() == RunController.AWAIT_PLAY


## Returns true when there is a play to follow, so passing is allowed.
func _following() -> bool:
	var view: SeatView = _controller.table.seat_view()
	return view != null and view.public.current_play != null


## Returns the prompt line text while the player sits out.
func _prompt() -> String:
	return tr("table.sitting_out") if _active else ""
