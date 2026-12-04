class_name DemoSticker
extends Control
## The demo's sticker on the title (ADR 0045): a round street sticker stuck over the
## poster's sun, only when the game runs as the one-Year demo. Its sheet is painted
## (RoomParts.STICKER): a teal field in a thick pale border, die-cut, grained and scuffed
## at stage 0 with one edge lifting, then faded and stained, and from the stage the sun
## is an eye, torn at that edge so the eye looks out past it. A hard shadow lies under
## it in its own shape. Its words are type on it, a heading and one line from the string
## table, stuck a few degrees off level with the middle of their ink on the sticker's
## middle. They are set as large as the text size asks while every row keeps to the flat
## field every stage leaves whole, and never under Standard. The sheet wears; the words
## are the same at every stage. It is not a control: it takes no focus and no press.

## Where it is stuck and how it is set.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")
## The faces of its heading and of its line.
const FACES: Array[Font] = [CommonsTheme.BOLD, CommonsTheme.MEDIUM]

var _art: Texture2D = RoomKit.art(RoomParts.STICKER)
## The sizes its heading (x) and its line (y) are set at.
var _px: Vector2i = Vector2i(TextSize.px(PAGE.sticker_sizes.x), TextSize.px(PAGE.sticker_sizes.y))
## Its heading and its line as they are set, each broken into its rows.
var _set: Array[TextParagraph] = []
## Where each row's baseline starts, from the sticker's middle, before its lean.
var _starts: PackedVector2Array = []
## The box each row's ink fills, from the sticker's middle, before its lean.
var _inks: Array[Rect2] = []


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = " ".join(words())


## Sticks the sticker in a box of its parent, and sets its words: its line first and then
## its heading, each as large as the text size asks while every row keeps to the flat
## field, and never under Standard.
func stick(box: Rect2) -> void:
	position = box.position
	size = box.size
	var base: Vector2i = PAGE.sticker_sizes
	var line_fits: Callable = func(px: int) -> bool:
		return _holds(Vector2i(TextSize.least(base.x), px))
	_px.y = TextSize.fit(base.y, base.y, line_fits)
	var heading_fits: Callable = func(px: int) -> bool: return _holds(Vector2i(px, _px.y))
	_px.x = TextSize.fit(base.x, base.x, heading_fits)
	_lay(_px)
	queue_redraw()


## Its heading and its line.
func words() -> PackedStringArray:
	return [tr("title.demo.heading"), tr("title.demo.line")]


## The sizes its heading (x) and its line (y) are set at, for tests.
func words_px() -> Vector2i:
	return _px


## Its rows as they are broken, the heading's and then the line's, for tests.
func rows() -> PackedStringArray:
	var said: PackedStringArray = []
	var both: PackedStringArray = words()
	for which: int in _set.size():
		for row: int in _set[which].get_line_count():
			var span: Vector2i = _set[which].get_line_range(row)
			said.append(both[which].substr(span.x, span.y - span.x).strip_edges())
	return said


## The box each row's ink fills, from the sticker's middle, before its lean, for tests.
func row_inks() -> Array[Rect2]:
	return _inks


## Where a point of the sticker, given from its middle before its lean, lies on the
## screen, for tests.
func on_screen(point: Vector2) -> Vector2:
	return get_global_transform() * (size / 2.0 + point.rotated(_lean()))


func _lean() -> float:
	return deg_to_rad(PAGE.sticker_lean)


## True when words of a pair of sizes keep to the sticker's flat field: every corner of
## every row's ink, as the words lean, within the field's round and short of the side it
## lifts and tears from.
func _holds(px: Vector2i) -> bool:
	_lay(px)
	var half: float = size.x / 2.0
	var torn: Vector3 = PAGE.sticker_torn
	for ink: Rect2 in _inks:
		for corner: Vector2 in (
			[
				ink.position,
				Vector2(ink.end.x, ink.position.y),
				ink.end,
				Vector2(ink.position.x, ink.end.y)
			]
			as Array[Vector2]
		):
			var lies: Vector2 = corner.rotated(_lean())
			if lies.length() > PAGE.sticker_field * half:
				return false
			if lies.dot(Vector2(torn.x, torn.y)) > torn.z * half:
				return false
	return true


## Sets the words at a pair of sizes: every row with the middle of its ink on the
## sticker's middle across, and the whole block's ink on its middle up and down.
func _lay(px: Vector2i) -> void:
	var both: PackedStringArray = words()
	_set.clear()
	_starts.clear()
	_inks.clear()
	var baseline: float = 0.0
	for which: int in both.size():
		var block: TextParagraph = TextParagraph.new()
		block.add_string(both[which], FACES[which], px[which])
		block.width = PAGE.sticker_measure[which] * px[which]
		_set.append(block)
		for row: int in block.get_line_count():
			if not _inks.is_empty():
				baseline += px[which] * PAGE.sticker_leading[which if row > 0 else 2]
			var ink: Rect2 = TypeInk.box(block.get_line_rid(row))
			var start: Vector2 = Vector2(-ink.get_center().x, baseline)
			_starts.append(start)
			_inks.append(Rect2(start + ink.position, ink.size))
	var whole: Rect2 = _inks[0]
	for ink: Rect2 in _inks:
		whole = whole.merge(ink)
	var lift: Vector2 = Vector2(0.0, -whole.get_center().y)
	for row: int in _inks.size():
		_starts[row] += lift
		_inks[row].position += lift


func _draw() -> void:
	var cast: Vector3 = PAGE.sticker_shadow
	var fall: Vector2 = Vector2(cast.x, cast.y) * size.x / PAGE.sticker_box.size.x
	draw_texture_rect(_art, Rect2(fall, size), false, Color(0.0, 0.0, 0.0, cast.z))
	draw_texture_rect(_art, Rect2(Vector2.ZERO, size), false)
	draw_set_transform(size / 2.0, _lean())
	var row: int = 0
	for block: TextParagraph in _set:
		for line: int in block.get_line_count():
			var top: Vector2 = _starts[row] - Vector2(0.0, block.get_line_ascent(line))
			block.draw_line(get_canvas_item(), top, line, PAGE.sticker_ink)
			row += 1
