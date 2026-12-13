class_name BooksNotice
extends Control
## Full-screen notice that the books were corrected. It listens to the run's live events and,
## on BOOKS_CORRECTED, covers whatever screen is showing with a stamp sound. One button
## acknowledges it; while it shows it takes all key and button input and nodes registered with
## hold() stop processing. Notices that arrive meanwhile queue behind it.

## Sent when the player acknowledges a notice, before the next queued one shows.
signal acknowledged

## Dark veil over the screen behind the notice.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.82)
## Sheet width, matching the other dialog sheets so the longest notice fits at the largest text
## size.
const WIDTH: float = 1040.0
## Size of the notice's body text at the standard text size.
const BODY_SIZE: int = 24
## Size of the filed line under the body at the standard text size.
const LINE_SIZE: int = 22
## Draw order, above the arrival's layer.
const DRAW_ORDER: int = TutorialLayer.DRAW_ORDER + 2
## Canvas layer the app puts the notice on, above the pause menu's.
const LAYER: int = PauseMenu.LAYER + 1

var _controller: RunController = null
var _queue: Array[BooksNoticeText] = []
var _shown: BooksNoticeText = null
var _sheet: VBoxContainer
var _eyebrow: Label
var _title: Label
var _body: Label
var _lines: VBoxContainer = VBoxContainer.new()
var _filed: Label
var _ok: Button
## Nodes that stop processing while a notice shows, such as the table's event queue. Held
## weakly so a screen that is left can free its nodes.
var _held: Array[WeakRef] = []


func _ready() -> void:
	# Set anchors and offsets together; anchors alone keep the current size, which is zero.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = DRAW_ORDER
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_sheet = ScreenKit.card(Vector2(WIDTH, 0))
	_sheet.add_theme_constant_override("separation", 14)
	_eyebrow = ScreenKit.eyebrow("")
	_title = ScreenKit.styled("", CommonsTheme.HEADLINE)
	_title.add_theme_color_override("font_color", ScreenKit.RED)
	_body = ScreenKit.label("", BODY_SIZE, ScreenKit.INK)
	_lines.add_theme_constant_override("separation", 6)
	_filed = ScreenKit.label("", LINE_SIZE, ScreenKit.INK)
	_ok = ScreenKit.button(tr("notice.ok"), CommonsTheme.PRIMARY)
	_ok.pressed.connect(_acknowledge)
	for piece: Control in [_eyebrow, _title, _body, _lines, _filed, _ok]:
		_sheet.add_child(piece)
	SheetPad.column(_sheet)
	center.add_child(ScreenKit.card_panel(_sheet))
	visible = false
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Listens to `controller`'s live events. The replay a screen plays when it joins a run comes
## from the log and never shows a notice.
func watch(controller: RunController) -> void:
	_controller = controller
	controller.event_emitted.connect(_on_event)


## Stops `node` processing while a notice shows, so a table's event queue waits behind it.
func hold(node: Node) -> void:
	var kept: Array[WeakRef] = []
	for held: WeakRef in _held:
		if held.get_ref() != null and held.get_ref() != node:
			kept.append(held)
	kept.append(weakref(node))
	_held = kept
	if visible:
		node.set_process(false)


## True while a notice is on screen, so the table holds its events until it clears.
func is_showing() -> bool:
	return visible


## The lines of the notice showing now, for tests and the playtest.
func shown_lines() -> PackedStringArray:
	return PackedStringArray() if _shown == null else _shown.all_lines()


## The acknowledge button, for tests.
func acknowledge_button() -> Button:
	return _ok


## Number of notices queued behind the one showing.
func waiting() -> int:
	return _queue.size()


func _on_event(event: RunEvent) -> void:
	if event.type != RunEvent.Type.BOOKS_CORRECTED:
		return
	var dark: Array[String] = []
	if _controller.has_run():
		dark = _controller.run.dark_figures()
	_queue.append(BooksNoticeText.of(event.correction, dark))
	if not visible:
		_show_next()


func _show_next() -> void:
	_shown = _queue.pop_front()
	_eyebrow.text = _shown.eyebrow.to_upper()
	_title.text = _shown.title
	_body.text = WordBox.last_two_held(_shown.body)
	# The notice outlives screens, so it applies the current text size itself.
	_body.add_theme_font_size_override("font_size", TextSize.px(BODY_SIZE))
	_filed.add_theme_font_size_override("font_size", TextSize.px(LINE_SIZE))
	ScreenKit.clear(_lines)
	for line: String in _shown.lines:
		_lines.add_child(ScreenKit.label(WordBox.last_two_held(line), LINE_SIZE, ScreenKit.INK))
	_lines.visible = not _shown.lines.is_empty()
	_filed.text = _shown.filed
	visible = true
	move_to_front()
	_process_held(false)
	Audio.play(AudioEvents.STORE_BUY)
	UiMotion.stamp(ScreenKit.card_panel(_sheet))
	_ok.grab_focus()


func _acknowledge() -> void:
	if not _queue.is_empty():
		_show_next()
		return
	visible = false
	_shown = null
	_process_held(true)
	acknowledged.emit()


func _process_held(is_on: bool) -> void:
	for held: WeakRef in _held:
		var found: Object = held.get_ref()
		var node: Node = found as Node
		if node != null:
			node.set_process(is_on)


## While the notice shows it takes every key and button: accept acknowledges it and nothing
## else reaches the screen below. Mouse input goes through the GUI, where the dim blocks it.
func _input(event: InputEvent) -> void:
	if not visible or event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		_acknowledge()
	elif not _ok.has_focus():
		_ok.grab_focus()


## Returns the focus to the button when a screen under the notice takes it.
func _on_focus_changed(control: Control) -> void:
	if visible and control != _ok:
		_ok.grab_focus.call_deferred()
