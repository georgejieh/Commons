class_name DebuffNote
extends PanelContainer
## The slip of paper that says which debuff moved cards to or from the player and which
## cards moved (DebuffMoments). It stands on the board's centre line over the middle of the
## pile's room, which is bare while cards pass, clear of the leaflets, the notice and the
## seats (fix 18), on two lines when one would run past the pile's room, and stays up
## MotionPresets.debuff_note_hold seconds, with motion or without (fix 20).

## The note's type at Standard.
const NOTE_SIZE: int = 18
## The note's paper padding, in pixels.
const NOTE_PADDING: int = 22

var _words: Label = Label.new()
var _said: String = ""
var _stand: Tween = null


func _init() -> void:
	add_theme_stylebox_override("panel", ScreenKit.paper_style(NOTE_PADDING))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_words.add_theme_font_size_override("font_size", TextSize.px(NOTE_SIZE))
	_words.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_words.add_theme_color_override("font_color", ScreenKit.INK)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_words)


## Puts text up in its place, for the note's hold from now; a note already up gives way.
func say(text: String) -> void:
	_said = text
	var room: float = TableDesk.pile_rect().size.x - NOTE_PADDING * 2.0
	_words.text = text if _across(text) <= room else _two_lines(text)
	reset_size()
	# The words fill the paper inside its padding now, not at the next sort.
	var paper: StyleBox = get_theme_stylebox("panel")
	fit_child_in_rect(_words, Rect2(paper.get_offset(), size - paper.get_minimum_size()))
	var middle: Vector2 = Vector2(TableDesk.centre_x(), TableDesk.pile_rect().get_center().y)
	var parent: Control = get_parent_control()
	var origin: Vector2 = parent.global_position if parent != null else Vector2.ZERO
	var room_on_screen: Vector2 = get_viewport_rect().size - size
	position = (middle - size / 2.0 - origin).clamp(Vector2.ZERO, room_on_screen.max(Vector2.ZERO))
	visible = true
	UiMotion.end(_stand)
	_stand = create_tween()
	_stand.tween_interval(UiMotion.PRESETS.debuff_note_hold)
	_stand.tween_callback(hide)


## How wide text is set in the note's type.
func _across(text: String) -> float:
	var font: Font = _words.get_theme_font("font")
	var type: int = _words.get_theme_font_size("font_size")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, type).x


## text on two lines broken at the space that leaves the longer line shortest.
func _two_lines(text: String) -> String:
	var best: String = text
	var widest: float = INF
	var at: int = text.find(" ")
	while at >= 0:
		var first: String = text.left(at)
		var second: String = text.substr(at + 1)
		var longer: float = maxf(_across(first), _across(second))
		if longer < widest:
			widest = longer
			best = first + "\n" + second
		at = text.find(" ", at + 1)
	return best


## Seconds the note has still to stand, 0 when it is down.
func remaining() -> float:
	if not visible or _stand == null or not _stand.is_valid():
		return 0.0
	return maxf(UiMotion.PRESETS.debuff_note_hold - _stand.get_total_elapsed_time(), 0.0)


## Takes the note down at once.
func put_away() -> void:
	UiMotion.end(_stand)
	_stand = null
	visible = false


## The note's words while it shows, for tests.
func shown_text() -> String:
	return _said if visible else ""
