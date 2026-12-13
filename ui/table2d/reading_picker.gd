class_name ReadingPicker
extends Control
## Slip that asks how the chosen cards should be played when more than one reading is
## possible. It is placed beside the cards by SlipPlacer and lists each reading, strongest
## first. Focus starts on the strongest; up and down move it, confirm plays the focused
## reading, and cancel or a click outside closes the slip and keeps the selection. The table
## stays visible but dimmed.

## Emitted with the reading the player picked; the selection is played that way.
signal chosen(reading: Pattern)
## Emitted when the slip closes, whether a reading was picked or the player cancelled.
signal closed

## Minimum y of the slip's top, below the HUD, in pixels.
const TOP: float = 96.0
## Gap between the slip and the cards it asks about, in pixels.
const GAP: float = 8.0
## Slip width, in pixels.
const WIDTH: float = 520.0
## Colour and opacity of the dim behind the slip.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.45)
## Padding of the slip's paper, in pixels.
const PADDING: int = 22
## Font size of the readings at the standard text size.
const FONT_SIZE: int = 22

## Parent of the slip that carries its fit scale, so the slip's own scale is left to the
## entrance animation.
var _holder: Control = Control.new()
var _slip: PanelContainer = PanelContainer.new()
var _list: VBoxContainer = VBoxContainer.new()
var _cancel: Button
var _buttons: Array[Button] = []
var _readings: Array[Pattern] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_slip.add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	_slip.custom_minimum_size = Vector2(WIDTH, 0)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_holder.add_child(_slip)
	_list.add_theme_constant_override("separation", 10)
	_slip.add_child(_list)
	_list.add_child(ScreenKit.eyebrow(tr("reading.title")))
	_cancel = ScreenKit.button(tr("reading.cancel"), CommonsTheme.GHOST)
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel.pressed.connect(close)
	_list.add_child(_cancel)
	visible = false


## Opens the slip listing `readings`, strongest first, with focus on the first, beside
## `cards_rect` (the screen rect of the cards they read).
func open(readings: Array[Pattern], cards_rect: Rect2) -> void:
	_readings = readings.duplicate()
	for button: Button in _buttons:
		_list.remove_child(button)
		button.queue_free()
	_buttons.clear()
	var words: PackedStringArray = ReadingText.describe_all(_readings)
	for index: int in _readings.size():
		var kind: String = CommonsTheme.PRIMARY if index == 0 else CommonsTheme.SECONDARY
		var button: Button = ScreenKit.button(words[index], kind)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", TextSize.px(FONT_SIZE))
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_choose.bind(index))
		_list.add_child(button)
		_list.move_child(button, index + 1)
		_buttons.append(button)
	_cancel.focus_mode = Control.FOCUS_ALL
	visible = true
	move_to_front()
	_place(cards_rect)
	_keep_focus_inside()
	_buttons[0].grab_focus()
	UiMotion.enter([_slip] as Array[Control])


## Closes the slip without playing; the selection stays as it was.
func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## Handles keyboard and gamepad input while the slip is open: up and down move focus,
## confirm plays the focused reading, cancel closes. Other keys are kept from the table.
## Returns true when the slip is open, so the table ignores the event.
func handle(event: InputEvent) -> bool:
	if not visible:
		return false
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_down", true):
		_step(1)
	elif event.is_action_pressed("ui_up", true):
		_step(-1)
	elif event.is_action_pressed("ui_accept"):
		var focus_index: int = focused()
		if focus_index >= 0 and focus_index < _buttons.size():
			_choose(focus_index)
		elif focus_index == _buttons.size():
			close()
	return true


## Index of the focused choice, the readings' count for Cancel, or -1 if none.
func focused() -> int:
	for index: int in _buttons.size():
		if _buttons[index].has_focus():
			return index
	return _buttons.size() if _cancel.has_focus() else -1


## The reading texts as listed, for tests.
func shown() -> PackedStringArray:
	var words: PackedStringArray = []
	for button: Button in _buttons:
		words.append(button.text)
	return words


## Screen rect of the slip.
func slip_rect() -> Rect2:
	return _slip.get_global_rect()


## The button for reading `index`, strongest first, for tests.
func choice(index: int) -> Button:
	return _buttons[index]


## The slip's Cancel button, for tests.
func cancel_button() -> Button:
	return _cancel


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	var is_outside: bool = click != null and not slip_rect().has_point(click.global_position)
	if is_outside and click.pressed:
		close()
		accept_event()


func _step(offset: int) -> void:
	var count: int = _buttons.size() + 1
	var target: int = clampi(focused() + offset, 0, count - 1)
	if target == _buttons.size():
		_cancel.grab_focus()
	else:
		_buttons[target].grab_focus()


func _choose(index: int) -> void:
	var reading: Pattern = _readings[index]
	visible = false
	chosen.emit(reading)


## Wires focus so up and down move through the choices and Cancel, stopping at the ends, and
## left and right stay put, so focus never leaves the slip.
func _keep_focus_inside() -> void:
	var order: Array[Button] = _buttons.duplicate()
	order.append(_cancel)
	for index: int in order.size():
		var button: Button = order[index]
		var above: Button = order[maxi(index - 1, 0)]
		var below: Button = order[mini(index + 1, order.size() - 1)]
		button.focus_neighbor_top = button.get_path_to(above)
		button.focus_neighbor_bottom = button.get_path_to(below)
		button.focus_previous = button.get_path_to(above)
		button.focus_next = button.get_path_to(below)
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)


## Places the slip beside `cards_rect` using SlipPlacer, with its top no higher than TOP. A
## slip taller than the room above the cards is scaled down whole (four wild cards can have
## over a dozen readings), so every reading and Cancel stays clickable.
func _place(cards_rect: Rect2) -> void:
	_slip.reset_size()
	var slip_height: float = _slip.get_combined_minimum_size().y
	var room: float = cards_rect.position.y - GAP - TOP
	var fit_scale: float = minf(1.0, room / slip_height) if room > 0.0 else 1.0
	_slip.size = Vector2(WIDTH, slip_height)
	_slip.position = Vector2.ZERO
	_holder.scale = Vector2(fit_scale, fit_scale)
	var screen: Rect2 = Rect2(Vector2(0.0, TOP), get_viewport_rect().size - Vector2(0.0, TOP))
	var scaled_size: Vector2 = Vector2(WIDTH, slip_height) * fit_scale
	_holder.position = SlipPlacer.place(scaled_size, cards_rect, GAP, screen, get_parent(), self)
