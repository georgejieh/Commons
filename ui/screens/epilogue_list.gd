class_name EpilogueList
extends ScrollContainer
## The ending's epilogue lines, revealed one after another, or all at once with reduced
## motion or when skipped. The list scrolls by wheel, keyboard or gamepad when it overflows.

## Emitted once every line has been shown.
signal revealed

## Font size of an epilogue line at the standard text size.
const LINE_SIZE: int = 22
## Gap between lines, in pixels.
const LINE_GAP: int = 14
## Seconds a line takes to fade in.
const FADE: float = 0.2
## Pixels scrolled by one up or down press.
const STEP: int = 90

var _column: VBoxContainer = VBoxContainer.new()
var _lines: Array[Label] = []
var _shown: int = 0
var _tween: Tween = null
var _done: bool = false


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = false
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", LINE_GAP)
	add_child(_column)
	get_v_scroll_bar().changed.connect(_update_focus)


## Fills the list with a label for each line, hidden until it is revealed.
func set_lines(lines: Array[String]) -> void:
	for line: String in lines:
		var label: Label = ScreenKit.label(line, LINE_SIZE, ScreenKit.INK)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.modulate.a = 0.0
		_column.add_child(label)
		_lines.append(label)


## The line labels in order, for tests.
func line_labels() -> Array[Label]:
	return _lines.duplicate()


## Reveals the lines `beat` seconds apart, or all at once with reduced motion.
func reveal(beat: float) -> void:
	if UiMotion.reduced() or _lines.is_empty():
		show_all()
		return
	_tween = create_tween()
	for index: int in _lines.size():
		_tween.tween_interval(beat)
		_tween.tween_callback(_show_line.bind(index))
	_tween.tween_callback(_finish)


## True until every line has been shown.
func is_revealing() -> bool:
	return not _done


## Number of lines revealed so far.
func shown_count() -> int:
	return _shown


## Reveals every line at once.
func show_all() -> void:
	if _tween != null:
		_tween.kill()
	for label: Label in _lines:
		label.modulate.a = 1.0
	_shown = _lines.size()
	_finish()


func _show_line(index: int) -> void:
	Audio.fill(AudioEvents.MOTION_PULSE)
	_shown = index + 1
	var label: Label = _lines[index]
	var fade_in: Tween = label.create_tween()
	fade_in.tween_property(label, "modulate:a", 1.0, FADE)
	ensure_control_visible(label)


func _finish() -> void:
	_tween = null
	if _done:
		return
	_done = true
	revealed.emit()


func _update_focus() -> void:
	var bar: VScrollBar = get_v_scroll_bar()
	focus_mode = Control.FOCUS_ALL if bar.max_value > bar.page + 1.0 else Control.FOCUS_NONE


## True while the lines overflow the page, so the list takes focus for scrolling.
func can_scroll() -> bool:
	return focus_mode == Control.FOCUS_ALL


func _gui_input(event: InputEvent) -> void:
	var bar: VScrollBar = get_v_scroll_bar()
	var bottom: float = bar.max_value - bar.page
	if event.is_action_pressed("ui_down") and scroll_vertical < bottom - 1.0:
		scroll_vertical += STEP
		accept_event()
	elif event.is_action_pressed("ui_up") and scroll_vertical > 0:
		scroll_vertical -= STEP
		accept_event()
