class_name ResultBanner
extends Control
## The round's result on the table's banner (Callout, ADR 0047) stands until the player
## lets it go. Once the banner is in and has stood MotionPresets.result_least_read, a click
## or a tap anywhere, or the confirm action, sends it off, and that input reaches nothing
## else. While it stands this covers the window over the rest of the table and holds the
## focus, so no card, button or key of the table answers, and the event queue holds its
## events (EventPlayer.waits_for). Escape still opens the menu, which stands over it, and the
## arrival's Skip, drawn over the table, still takes its click. The banner's third line says
## how to go on: the confirm key's name and the click, or the pad's button once a pad was
## the last thing used.

## Emitted each time the player lets a result go.
signal let_go

## The action that lets a result go from the keys or a pad.
const CONFIRM: String = "ui_accept"

## True when a pad was the last thing the player used, at this table or one before it.
static var _pad: bool = false

## How many results have stood for the player at this table, for walks that let each go once.
var stood: int = 0

var _callout: Callout = null
var _player: EventPlayer = null
## Seconds left before the result may be let go.
var _left: float = 0.0
## True while a press made once the result may go is held: its release lets it go.
var _pressed: bool = false
var _focus_before: WeakRef = null


func _ready() -> void:
	top_level = true
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	# Neither an arrow nor Tab takes the focus off it while it stands.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		set_focus_neighbor(side, NodePath("."))
	focus_next = NodePath(".")
	focus_previous = NodePath(".")
	set_process(false)


## Gives it the banner it lets go and the queue it holds while the banner stands.
func setup(callout: Callout, player: EventPlayer) -> void:
	_callout = callout
	_player = player
	player.waits_for = callout.is_waiting


## How to let the result go, for the banner's third line: the confirm key and the click, or
## the pad's button when a pad was used last.
func hint() -> String:
	var button: String = ControlsPage.pad_name(CONFIRM) if _pad else ""
	if not button.is_empty():
		return tr("banner.go_on.pad").format({"button": button})
	return tr("banner.go_on").format({"key": confirm_key()})


## The name of the confirm action's key, as the Controls page names keys: the space bar
## while it is one of them, since it is the key under the thumb, and its first key if not.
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


## The round's result in one line, from the player's side: who paid whom, and how much,
## which the run logged with the round's end and the queue still holds (ADR 0047). A
## peasant's line names their teammate, by names. With nothing moved it says who won.
func line(landlord_won: bool, landlord: int, names: Dictionary[int, String]) -> String:
	var paid: RunEvent = _player.queued_before_deal(RunEvent.Type.STAKES_PAID)
	if paid == null:
		return tr("banner.landlord_wins" if landlord_won else "banner.peasants_win")
	var key: String = "banner.rent" if landlord_won else "banner.seized"
	if landlord == Seats.PLAYER:
		key += ".you"
	var teammate: String = names.get(Seats.teammate(Seats.PLAYER, landlord), "")
	return tr(key).format({"amount": Strings.score(paid.amount), "name": teammate})


## Stands over the table once the banner has been shouted with the hint, until the player
## lets it go.
func stand() -> void:
	if not _callout.is_waiting():
		return
	stood += 1
	var entrance: float = 0.0 if UiMotion.reduced() else Callout.WHIP_IN + Callout.SLAM
	_left = entrance + UiMotion.PRESETS.result_least_read
	_pressed = false
	# The last of the table's pieces, so it is the first a click finds.
	get_parent().move_child(self, -1)
	_cover()
	visible = true
	_focus_before = weakref(get_viewport().gui_get_focus_owner())
	if is_visible_in_tree():
		grab_focus()
	set_process(true)


## True once the result may be let go, for walks.
func can_let_go() -> bool:
	return visible and _left <= 0.0


func _process(delta: float) -> void:
	# A deal shown at once, as a skip shows it, takes the banner down by itself.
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
	var leant: bool = stick != null and absf(stick.axis_value) >= InputDevice.STICK
	if event is InputEventJoypadButton or leant:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = false


func _gui_input(event: InputEvent) -> void:
	if _take(event):
		accept_event()


## The focus gone elsewhere, a key still reaches it before the table's keys.
func _unhandled_input(event: InputEvent) -> void:
	if visible and _take(event):
		get_viewport().set_input_as_handled()


## Lets the result go on a click's release or the confirm action, once it may go, and
## keeps every other input from the table but Escape, which opens the menu. Returns true
## when it kept event.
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
	var out: float = _callout.let_go()
	_stop()
	_player.go_on_after(out)
	let_go.emit()


func _stop() -> void:
	set_process(false)
	visible = false
	_pressed = false
	var had: Object = _focus_before.get_ref() if _focus_before != null else null
	_focus_before = null
	var held: Control = had as Control
	if held != null and held.is_visible_in_tree() and held.focus_mode != Control.FOCUS_NONE:
		held.grab_focus()
