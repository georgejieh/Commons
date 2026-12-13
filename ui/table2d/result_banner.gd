class_name ResultBanner
extends Control
## Keeps the round's result banner (see Callout) on screen until the player dismisses it,
## by click or the confirm action, after MotionPresets.result_least_read. While shown it
## holds focus and the event queue (EventPlayer.waits_for); Escape still opens the menu.

## Emitted each time the player dismisses a result.
signal let_go

## Input action that dismisses a result from keys or a gamepad.
const CONFIRM: String = "ui_accept"

## True when a gamepad was the last input device used, at this table or an earlier one.
static var _pad: bool = false

## Number of results shown at this table, for tools that dismiss each once.
var stood: int = 0

var _callout: Callout = null
var _player: EventPlayer = null
## Seconds left before the result can be dismissed.
var _left: float = 0.0
## True while a press made after the result became dismissable is held; its release
## dismisses the result.
var _pressed: bool = false
var _focus_before: WeakRef = null


func _ready() -> void:
	top_level = true
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	# Keep focus on this control: arrows and Tab must not move it.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		set_focus_neighbor(side, NodePath("."))
	focus_next = NodePath(".")
	focus_previous = NodePath(".")
	set_process(false)


## Sets the `callout` banner it dismisses and the `player` queue it holds while the banner is
## shown.
func setup(callout: Callout, player: EventPlayer) -> void:
	_callout = callout
	_player = player
	player.waits_for = callout.is_waiting


## Text telling how to dismiss the result, for the banner's third line: the confirm key and
## click, or the gamepad button if a gamepad was used last.
func hint() -> String:
	var pad_button: String = ControlsPage.pad_name(CONFIRM) if _pad else ""
	if not pad_button.is_empty():
		return tr("banner.go_on.pad").format({"button": pad_button})
	return tr("banner.go_on").format({"key": confirm_key()})


## Name of the confirm action's key as the Controls page shows it: the space bar if it is
## bound to confirm, otherwise the first bound key.
static func confirm_key() -> String:
	var first: String = ""
	for event: InputEvent in InputMap.action_get_events(CONFIRM):
		var key: InputEventKey = event as InputEventKey
		if key == null:
			continue
		var code: Key = KeyBindings.key_of(key)
		if code == KEY_SPACE:
			return KeyBindings.label(code)
		if first.is_empty():
			first = KeyBindings.label(code)
	return first


## The round's result as one line from the player's side: who paid whom and how much, read
## from the queued STAKES_PAID event. A peasant's line names their teammate (from `names`).
## If nothing moved it says who won.
func line(landlord_won: bool, landlord: int, names: Dictionary[int, String]) -> String:
	var paid: RunEvent = _player.queued_before_deal(RunEvent.Type.STAKES_PAID)
	if paid == null:
		return tr("banner.landlord_wins" if landlord_won else "banner.peasants_win")
	var key: String = "banner.rent" if landlord_won else "banner.seized"
	if landlord == Seats.PLAYER:
		key += ".you"
	var teammate: String = names.get(Seats.teammate(Seats.PLAYER, landlord), "")
	return tr(key).format({"amount": Strings.score(paid.amount), "name": teammate})


## Shows over the table after the banner has been called out with the hint, until the player
## dismisses it.
func stand() -> void:
	if not _callout.is_waiting():
		return
	stood += 1
	var entrance: float = 0.0 if UiMotion.reduced() else Callout.WHIP_IN + Callout.SLAM
	_left = entrance + UiMotion.PRESETS.result_least_read
	_pressed = false
	# Make it the last child so it is the first to receive clicks.
	get_parent().move_child(self, -1)
	_cover()
	visible = true
	_focus_before = weakref(get_viewport().gui_get_focus_owner())
	if is_visible_in_tree():
		grab_focus()
	set_process(true)


## True once the result can be dismissed, for tools.
func can_let_go() -> bool:
	return visible and _left <= 0.0


func _process(delta: float) -> void:
	# A deal shown at once (as when skipping) takes the banner down by itself.
	if not _callout.is_waiting():
		_stop()
		return
	_left -= delta
	_cover()


func _cover() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _input(event: InputEvent) -> void:
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	var is_leaning: bool = stick != null and absf(stick.axis_value) >= InputDevice.STICK
	if event is InputEventJoypadButton or is_leaning:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = false


func _gui_input(event: InputEvent) -> void:
	if _take(event):
		accept_event()


## If focus is elsewhere, keys still reach this before the table's keys.
func _unhandled_input(event: InputEvent) -> void:
	if visible and _take(event):
		get_viewport().set_input_as_handled()


## Dismisses the result on a click's release or the confirm action once allowed, and keeps
## all other input from the table except Escape, which opens the menu. Returns true when it
## consumed `event`.
func _take(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel"):
		return false
	var click: InputEventMouseButton = event as InputEventMouseButton
	if _left > 0.0:
		_pressed = false
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_pressed = true
		elif _pressed:
			_go()
	elif event.is_action_pressed(CONFIRM) and not event.is_echo():
		_go()
	return true


func _go() -> void:
	var exit_seconds: float = _callout.let_go()
	_stop()
	_player.go_on_after(exit_seconds)
	let_go.emit()


func _stop() -> void:
	set_process(false)
	visible = false
	_pressed = false
	var previous_object: Object = _focus_before.get_ref() if _focus_before != null else null
	_focus_before = null
	var previous_focus: Control = previous_object as Control
	if (
		previous_focus != null
		and previous_focus.is_visible_in_tree()
		and previous_focus.focus_mode != Control.FOCUS_NONE
	):
		previous_focus.grab_focus()
