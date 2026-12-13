class_name DebuffNote
extends PanelContainer
## Slip of paper naming the debuff that moved cards to or from the player, and which cards
## moved (DebuffMoments). It is centred on the board's centre line over the middle of the pile's
## room, which is empty while cards pass, clear of the leaflets, the notice and the seats. It
## breaks onto two lines when one would run past the pile's room, and stays up for
## MotionPresets.debuff_note_hold seconds with or without motion.

## Font size of the note at the standard text size.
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


## Shows `text` in its place for the note's hold time; replaces a note already up.
func say(text: String) -> void:
	_said = text
	var max_width: float = TableDesk.pile_rect().size.x - NOTE_PADDING * 2.0
	_words.text = text if _across(text) <= max_width else _two_lines(text)
	reset_size()
	# Fit the words to the paper inside its padding now, not at the next sort.
	var paper: StyleBox = get_theme_stylebox("panel")
	fit_child_in_rect(_words, Rect2(paper.get_offset(), size - paper.get_minimum_size()))
	var pile_center: Vector2 = Vector2(TableDesk.centre_x(), TableDesk.pile_rect().get_center().y)
	var parent: Control = get_parent_control()
	var origin: Vector2 = parent.global_position if parent != null else Vector2.ZERO
	var room_on_screen: Vector2 = get_viewport_rect().size - size
	position = (pile_center - size / 2.0 - origin).clamp(
		Vector2.ZERO, room_on_screen.max(Vector2.ZERO)
	)
	visible = true
	UiMotion.end(_stand)
	_stand = create_tween()
	_stand.tween_interval(UiMotion.PRESETS.debuff_note_hold)
	_stand.tween_callback(hide)


## Width of `text` set in the note's font.
func _across(text: String) -> float:
	var font: Font = _words.get_theme_font("font")
	var font_size: int = _words.get_theme_font_size("font_size")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Returns `text` on two lines, broken at the space that makes the longer line shortest.
func _two_lines(text: String) -> String:
	var best: String = text
	var widest: float = INF
	var space_index: int = text.find(" ")
	while space_index >= 0:
		var first: String = text.left(space_index)
		var second: String = text.substr(space_index + 1)
		var longer: float = maxf(_across(first), _across(second))
		if longer < widest:
			widest = longer
			best = first + "\n" + second
		space_index = text.find(" ", space_index + 1)
	return best


## Seconds the note stays up, 0 when it is down.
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
