class_name DemoSticker
extends Control
## Round street sticker stuck over the title poster's sun, shown only when the game runs as the
## one-Year demo. Its painted sheet (RoomParts.STICKER) wears with corruption stage: scuffed
## with a lifting edge at stage 0, then faded and stained, with the sun turning into an eye
## torn at that edge. A hard shadow lies under it. A heading and one line of text sit on it,
## tilted a few degrees and centred by their ink. It takes no focus or input.

## Page data saying where the sticker is stuck and how it is set.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")
## Fonts of the heading and of the line.
const FACES: Array[Font] = [CommonsTheme.BOLD, CommonsTheme.MEDIUM]

var _art: Texture2D = RoomKit.art(RoomParts.STICKER)
## Text sizes of the heading (x) and the line (y).
var _px: Vector2i = Vector2i(TextSize.px(PAGE.sticker_sizes.x), TextSize.px(PAGE.sticker_sizes.y))
## Heading and line as laid out, each broken into rows.
var _set: Array[TextParagraph] = []
## Start of each row's baseline, relative to the sticker's centre, before the tilt.
var _starts: PackedVector2Array = []
## Box each row's ink fills, relative to the sticker's centre, before the tilt.
var _inks: Array[Rect2] = []


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = " ".join(words())


## Places the sticker in `box` (relative to its parent) and sets its text: the line first, then
## the heading, each as large as the text size allows while every row stays inside the flat
## field, and never below standard size.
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


## Returns the heading and the line.
func words() -> PackedStringArray:
	return [tr("title.demo.heading"), tr("title.demo.line")]


## Returns the text sizes of the heading (x) and the line (y), for tests.
func words_px() -> Vector2i:
	return _px


## Returns the rows as broken, the heading's then the line's, for tests.
func rows() -> PackedStringArray:
	var row_texts: PackedStringArray = []
	var texts: PackedStringArray = words()
	for part_index: int in _set.size():
		for row: int in _set[part_index].get_line_count():
			var span: Vector2i = _set[part_index].get_line_range(row)
			row_texts.append(texts[part_index].substr(span.x, span.y - span.x).strip_edges())
	return row_texts


## Returns the box each row's ink fills, relative to the sticker's centre before the tilt, for
## tests.
func row_inks() -> Array[Rect2]:
	return _inks


## Returns the screen position of `point`, given relative to the sticker's centre before the
## tilt, for tests.
func on_screen(point: Vector2) -> Vector2:
	return get_global_transform() * (size / 2.0 + point.rotated(_lean()))


func _lean() -> float:
	return deg_to_rad(PAGE.sticker_lean)


## True when text at sizes `px` stays on the sticker's flat field: every corner of every row's
## ink, after the tilt, lies within the field's circle and short of the side that lifts and
## tears.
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
			var tilted_corner: Vector2 = corner.rotated(_lean())
			if tilted_corner.length() > PAGE.sticker_field * half:
				return false
			if tilted_corner.dot(Vector2(torn.x, torn.y)) > torn.z * half:
				return false
	return true


## Lays out the text at sizes `px`: each row centred horizontally by its ink, and the whole
## block's ink centred vertically on the sticker.
func _lay(px: Vector2i) -> void:
	var texts: PackedStringArray = words()
	_set.clear()
	_starts.clear()
	_inks.clear()
	var baseline: float = 0.0
	for part_index: int in texts.size():
		var paragraph: TextParagraph = TextParagraph.new()
		paragraph.add_string(texts[part_index], FACES[part_index], px[part_index])
		paragraph.width = PAGE.sticker_measure[part_index] * px[part_index]
		_set.append(paragraph)
		for row: int in paragraph.get_line_count():
			if not _inks.is_empty():
				baseline += px[part_index] * PAGE.sticker_leading[part_index if row > 0 else 2]
			var ink: Rect2 = TypeInk.box(paragraph.get_line_rid(row))
			var start: Vector2 = Vector2(-ink.get_center().x, baseline)
			_starts.append(start)
			_inks.append(Rect2(start + ink.position, ink.size))
	var all_ink: Rect2 = _inks[0]
	for ink: Rect2 in _inks:
		all_ink = all_ink.merge(ink)
	var recentre: Vector2 = Vector2(0.0, -all_ink.get_center().y)
	for row: int in _inks.size():
		_starts[row] += recentre
		_inks[row].position += recentre


func _draw() -> void:
	var shadow: Vector3 = PAGE.sticker_shadow
	var shadow_offset: Vector2 = Vector2(shadow.x, shadow.y) * size.x / PAGE.sticker_box.size.x
	draw_texture_rect(_art, Rect2(shadow_offset, size), false, Color(0.0, 0.0, 0.0, shadow.z))
	draw_texture_rect(_art, Rect2(Vector2.ZERO, size), false)
	draw_set_transform(size / 2.0, _lean())
	var row: int = 0
	for paragraph: TextParagraph in _set:
		for line: int in paragraph.get_line_count():
			var top: Vector2 = _starts[row] - Vector2(0.0, paragraph.get_line_ascent(line))
			paragraph.draw_line(get_canvas_item(), top, line, PAGE.sticker_ink)
			row += 1
