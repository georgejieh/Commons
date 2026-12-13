class_name ControlsPage
extends VBoxContainer
## Page for rebinding the table actions, used at the title and in the pause menu. Each action
## shows its key and gamepad button; pressing a key's ticket binds the next key pressed.
## Menu keys are not listed and never change, so no binding can lock a player out.

## Emitted when Back is pressed, or Escape outside key capture.
signal left

## Gamepad buttons the actions use, mapped to the end of their string key.
const PAD_NAMES: Dictionary[JoyButton, String] = {
	JOY_BUTTON_A: "a",
	JOY_BUTTON_B: "b",
	JOY_BUTTON_X: "x",
	JOY_BUTTON_Y: "y",
	JOY_BUTTON_BACK: "view",
	JOY_BUTTON_START: "menu",
	JOY_BUTTON_LEFT_SHOULDER: "l1",
	JOY_BUTTON_RIGHT_SHOULDER: "r1",
	JOY_BUTTON_LEFT_STICK: "l3",
	JOY_BUTTON_DPAD_UP: "dpad_up",
	JOY_BUTTON_DPAD_DOWN: "dpad_down",
	JOY_BUTTON_DPAD_LEFT: "dpad_left",
	JOY_BUTTON_DPAD_RIGHT: "dpad_right",
}
## Format of each key ticket's node name, used for focus and in tests.
const TICKET: String = "Key_%s"
## Size of an action's name at standard text.
const NAME_SIZE: int = 24
## Size of an action's gamepad button name at standard text.
const PAD_SIZE: int = 22
## Height of the rows, in pixels, before they scroll inside the sheet, so Back stays on screen
## at the largest text size. Used when the page has no header of its own (the pause menu).
const ROWS_CAP: float = 600.0
## Same cap for a page with a header of its own, which leaves less height.
const ROWS_CAP_UNDER_HEADER: float = 540.0

var _tickets: Dictionary[String, Button] = {}
## The Hint row's cells: name, ticket and gamepad button.
var _hint_row: Array[Control] = []
var _rows_scroll: ProseScroll
var _rows_cap: float = 0.0
var _restore: Button
var _back: Button
## The action waiting for a key, or "" when none is, and the frame the wait began in.
var _capturing: String = ""
var _capture_frame: int = -1


## Builds the page. With `titled`, the sheet carries the page's name, for a place with no
## header of its own; otherwise the rows leave room for a header.
func _init(titled: bool = false) -> void:
	add_theme_constant_override("separation", 16)
	var sheet: VBoxContainer = ScreenKit.card(Vector2(760, 0))
	sheet.add_theme_constant_override("separation", 14)
	if titled:
		sheet.add_child(ScreenKit.eyebrow(tr("controls.title")))
	sheet.add_child(ScreenKit.styled(tr("controls.help"), CommonsTheme.CAPTION))
	var grid: GridContainer = _rows()
	var rows: ProseScroll = ProseScroll.new(grid)
	_rows_scroll = rows
	_rows_cap = ROWS_CAP if titled else ROWS_CAP_UNDER_HEADER
	rows.fit_to(_rows_cap)
	grid.sort_children.connect(_whole_rows.bind(grid))
	ScrollFade.over(rows)
	sheet.add_child(rows)
	_restore = ScreenKit.button(tr("controls.restore"), CommonsTheme.GHOST)
	_restore.pressed.connect(restore_defaults)
	sheet.add_child(_restore)
	add_child(ScreenKit.card_panel(sheet))
	_back = ScreenKit.button(tr("settings.back"), CommonsTheme.PRIMARY)
	_back.size_flags_horizontal = Control.SIZE_FILL
	_back.pressed.connect(_leave)
	add_child(_back)
	_show_hint_row()
	visibility_changed.connect(_on_visibility)


## The rows' scroll, for tests.
func rows_scroll() -> ProseScroll:
	return _rows_scroll


## Sizes the scroll to end at the last row that fits under its cap, so no row is cut off at
## the edge and the next one lies whole below it.
func _whole_rows(grid: GridContainer) -> void:
	var content_height: float = grid.get_combined_minimum_size().y
	if content_height <= _rows_cap:
		_rows_scroll.fit_to(_rows_cap)
		return
	var fitting_height: float = 0.0
	var cells: Array[Control] = []
	for child: Node in grid.get_children():
		if (child as Control).visible:
			cells.append(child as Control)
	var count: int = cells.size()
	for first_cell: int in range(0, count, grid.columns):
		var foot: float = 0.0
		for index: int in range(first_cell, mini(first_cell + grid.columns, count)):
			var cell: Control = cells[index]
			foot = maxf(foot, cell.position.y + cell.size.y)
		if foot > _rows_cap:
			break
		fitting_height = foot
	_rows_scroll.fit_to(fitting_height if fitting_height > 0.0 else _rows_cap)


## Links focus so up and down step through the tickets, Restore defaults and Back and stop at
## the ends. Left and right keep focus in place so it never leaves the page.
func _link_focus() -> void:
	var order: Array[Button] = []
	for action: String in KeyBindings.ACTIONS:
		if _tickets[action].visible:
			order.append(_tickets[action])
	order.append_array([_restore, _back])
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


## Shows the Hint row only while the Hint is on, and relinks focus to skip it otherwise.
func _show_hint_row() -> void:
	for cell: Control in _hint_row:
		cell.visible = HintSetting.shown()
	_link_focus()


## Moves focus to the first key's ticket.
func focus_first() -> void:
	_tickets[KeyBindings.ACTIONS[0]].grab_focus()


## Returns the ticket showing an action's key; pressing it asks for a new key. For tests.
func ticket(action: String) -> Button:
	return _tickets[action]


## The ticket that restores the default keys, for tests.
func restore_button() -> Button:
	return _restore


## The Back button, for tests and the walks.
func back_button() -> Button:
	return _back


## The action waiting for a key, or "".
func capturing() -> String:
	return _capturing


## Starts waiting for a new key for `action`.
func capture(action: String) -> void:
	_capturing = action
	_capture_frame = Engine.get_process_frames()
	_tickets[action].text = tr("controls.press")


## Stops waiting for a key and shows the keys as bound.
func cancel_capture() -> void:
	_capturing = ""
	_show_keys()


## Cancels any capture, restores every key to its default, saves and shows the keys.
func restore_defaults() -> void:
	cancel_capture()
	Settings.bindings.restore_defaults()
	Settings.save()
	_show_keys()


## Returns the gamepad button name for `action` as the Steam Deck prints it, or "" for none.
static func pad_name(action: String) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		var button: InputEventJoypadButton = event as InputEventJoypadButton
		if button != null and PAD_NAMES.has(button.button_index):
			return TranslationServer.translate("controls.pad." + PAD_NAMES[button.button_index])
	return ""


func _rows() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	for heading: String in ["action", "key", "pad"]:
		grid.add_child(ScreenKit.eyebrow(tr("controls.heading." + heading)))
	for action: String in KeyBindings.ACTIONS:
		var action_label: Label = ScreenKit.label(tr("controls.action." + action), NAME_SIZE)
		action_label.custom_minimum_size = Vector2(200, 0)
		action_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(action_label)
		var key: Button = ScreenKit.button("", CommonsTheme.SECONDARY)
		key.name = TICKET % action
		key.pressed.connect(capture.bind(action))
		_tickets[action] = key
		grid.add_child(key)
		var pad: Label = ScreenKit.label(ControlsPage.pad_name(action), PAD_SIZE)
		pad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(pad)
		if action == KeyBindings.HINT:
			_hint_row.assign([action_label, key, pad])
	_show_keys()
	return grid


func _show_keys() -> void:
	for action: String in _tickets:
		_tickets[action].text = KeyBindings.label(Settings.bindings.key(action))


## While waiting for a key, takes every key, button and click: the next key press binds it, and
## Escape, the back button or a click cancels. Releases and the frame the wait began in are
## ignored so the press that started it is never taken as the key.
func _input(event: InputEvent) -> void:
	if _capturing.is_empty() or event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null:
		if event is InputEventMouseButton or event.is_action_pressed("ui_cancel"):
			cancel_capture()
		return
	if Engine.get_process_frames() == _capture_frame:
		return
	var pressed: Key = KeyBindings.key_of(key)
	if pressed == KEY_ESCAPE:
		cancel_capture()
	elif KeyBindings.allowed(pressed):
		Settings.bindings.bind(_capturing, pressed)
		Settings.save()
		cancel_capture()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	cancel_capture()
	left.emit()


func _on_visibility() -> void:
	if not is_visible_in_tree() and not _capturing.is_empty():
		cancel_capture()
	if is_visible_in_tree():
		_show_hint_row()
