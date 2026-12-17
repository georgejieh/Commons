class_name NoticeSheet
extends Control
## The content note as a printed notice lying open over the darkened desk, where the Rules
## booklet's spread lies: what the game shows and how to soften it, with a Continue plate at
## its foot. It grows out of the folded notice under the paperweight and shrinks back into it;
## under reduced motion it opens and closes at once. While it is open nothing under it takes
## a click or the focus.

## String keys of the notice's lines, in order.
const LINES: Array[String] = ["note.themes", "note.board", "note.settings"]

## The Continue plate at the notice's foot, its words the size of the desk's labels.
var go_on: PropButton = TutorialSlip.brass_plate("", ["note.continue"], PropButton.WORDS_SIZE)
## The notice's words, heads first, for tests.
var words: Array[Label] = []

var _layout: RegisterLayout = ArrivalDesk.LAYOUT
var _art: Texture2D = RoomKit.art(RoomParts.NOTICE)
var _dim: ColorRect = ColorRect.new()
var _paper: Control = Control.new()
var _rise: BookletRise = BookletRise.new(self, _paper)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = CheatSheet.DIM
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.size = _art.get_size()
	_paper.pivot_offset = _paper.size / 2.0
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	var eyebrow: Label = ScreenKit.eyebrow(tr("note.eyebrow"))
	var title: Label = ScreenKit.label(tr("note.title"), _layout.title_size, _red())
	title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	words.assign([eyebrow, title])
	for key: String in LINES:
		words.append(ScreenKit.label(tr(key), _layout.notice_size, _ink()))
	# A wrapped label grows to the height its text takes at the width it first had, and never
	# shrinks back, so each starts at the width it is laid at.
	var wide: float = _layout.notice_border.size.x - 2.0 * _layout.notice_pad
	for label: Label in words:
		label.size = Vector2(wide, 0.0)
		_paper.add_child(label)
	eyebrow.add_theme_color_override("font_color", _ink())
	go_on.text = tr("note.continue")
	go_on.glow().lit_by = go_on.has_focus
	# Nothing under the notice may take the focus while it is open.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		go_on.set_focus_neighbor(side, NodePath("."))
	go_on.focus_next = NodePath(".")
	go_on.focus_previous = NodePath(".")
	_paper.add_child(go_on)
	resized.connect(_lay)
	visible = false


## The notice's whole text, for tests.
func text() -> String:
	return "\n".join(LINES.map(func(key: String) -> String: return tr(key)))


## The notice's rect where it lies open, in the sheet's pixels.
func home() -> Rect2:
	var centre: Vector2 = TableDesk.DESK.spread.get_center()
	centre.y += (size.y - CheatSheet.STAGE_TALL) / 2.0
	return Rect2(centre - _paper.size / 2.0, _paper.size)


## The printed border's inside where the notice lies open, in the sheet's pixels.
func border() -> Rect2:
	var inside: Rect2 = _layout.notice_border
	return Rect2(home().position + inside.position, inside.size)


## The paper the notice is printed on, for tests and frames.
func paper() -> Control:
	return _paper


## How far open the notice is, from 0 in its slip to 1 open.
func openness() -> float:
	return _rise.share


## Opens the notice out of `slip` over the darkened desk and gives Continue the focus.
func open_from(slip: Control) -> void:
	visible = true
	_lay()
	_fade(1.0)
	_rise.open(slip)
	go_on.grab_focus()


## Opens the notice at once, as the page's first sight.
func open_now() -> void:
	visible = true
	_lay()
	_dim.modulate.a = 1.0
	_rise.at(1.0)
	go_on.grab_focus()


## Shrinks the notice back into `slip`, then hides it and calls `done`.
func put_away(slip: Control, done: Callable) -> void:
	go_on.release_focus()
	_fade(0.0)
	var finish: Callable = func() -> void:
		visible = false
		done.call()
	_rise.close(slip, finish)


func _fade(to: float) -> void:
	if UiMotion.reduced():
		_dim.modulate.a = to
		return
	var tween: Tween = _dim.create_tween()
	tween.tween_property(_dim, "modulate:a", to, TableDesk.DESK.rise_time)


## Places the notice and lays its words inside the border with even margins; the lines are
## fitted down when they would run past the plate, never under the standard size.
func _lay() -> void:
	_rise.set_home(home().position)
	if _rise.share >= 1.0:
		_rise.at(1.0)
	TutorialSlip.fit_plate(go_on, ["note.continue"], PropButton.WORDS_SIZE)
	go_on.size = go_on.get_combined_minimum_size()
	var inside: Rect2 = _layout.notice_border.grow(-_layout.notice_pad)
	var room: float = inside.size.y - go_on.size.y - _layout.notice_gap
	var fits: Callable = func(tried: int) -> bool: return _words_tall(inside.size.x, tried) <= room
	var px: int = TextSize.fit(_layout.notice_size, _layout.notice_size, fits)
	var y: float = inside.position.y
	for index: int in words.size():
		var label: Label = words[index]
		if index >= 2:
			label.add_theme_font_size_override("font_size", px)
		var tall: float = _tall(label, inside.size.x, label.get_theme_font_size("font_size"))
		label.position = Vector2(inside.position.x, y)
		label.size = Vector2(inside.size.x, tall)
		y += tall + _layout.notice_gap
	go_on.position = Vector2(
		inside.get_center().x - go_on.size.x / 2.0, inside.end.y - go_on.size.y
	)


## Height the words take at `width` with the lines at `px`, gaps included.
func _words_tall(width: float, px: int) -> float:
	var tall: float = 0.0
	for index: int in words.size():
		var label: Label = words[index]
		var font_px: int = px if index >= 2 else label.get_theme_font_size("font_size")
		tall += _tall(label, width, font_px) + _layout.notice_gap
	return tall


## Height of `label`'s text wrapped at `width` at font size `px`.
func _tall(label: Label, width: float, px: int) -> float:
	var font: Font = label.get_theme_font("font")
	return font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, px).y


func _draw_paper() -> void:
	var canvas_item: RID = _paper.get_canvas_item()
	RoomShadow.draw(canvas_item, ArtSilhouette.used(_art), RoomShadow.Kind.STANDS)
	_paper.draw_texture(_art, Vector2.ZERO)


func _ink() -> Color:
	return BowlGrime.faded(ScreenKit.INK, BowlGrime.wear())


func _red() -> Color:
	return BowlGrime.faded(ScreenKit.RED, BowlGrime.wear())
