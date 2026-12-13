class_name FileStamp
extends Control
## The family's file card on the title screen, shown while the profile's file holds an entry.
## It sits on top of the signpost, leaning slightly, with the file's name and entry count
## typed on it. The card is sized to fit its text. It takes no input.

## Layout of the card's text lines.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")

var _entries: int = 0
var _art: Texture2D = null
var _font: Font = ScreenKit.TYPEWRITER_BOLD
## Font size of the card's text.
var _px: int = TextSize.px(PAGE.card_size)


func _init(entries: int = 0) -> void:
	_entries = entries
	_art = RoomKit.art(RoomParts.FILE_CARD)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Places the card with its bottom left corner at `foot` in its parent's coordinates. The
## text is as large as the text size allows while the card's top stays below `ceiling`, and
## never smaller than the standard size.
func stand(foot: Vector2, ceiling: float) -> void:
	var fits: Callable = func(px: int) -> bool: return foot.y - _reach(extent(px)) >= ceiling
	_px = TextSize.fit(PAGE.card_size, PAGE.card_size, fits)
	size = extent(_px)
	position = foot - Vector2(0.0, size.y)
	pivot_offset = Vector2(0.0, size.y)
	rotation_degrees = -PAGE.card_lean
	queue_redraw()


## The card's two lines: the file's name and the entry count.
func words() -> PackedStringArray:
	return [tr("file.stamp.name"), Strings.count("file.stamp.entries", _entries)]


## Font size of the card's text, for tests.
func words_px() -> int:
	return _px


## Card size needed to fit the text at font size `px`: wide enough for the longer line,
## with the art's aspect ratio.
func extent(px: int) -> Vector2:
	var lines: PackedStringArray = words()
	var card_width: float = maxf(
		_wide(lines[0], px) / PAGE.card_name.size.x, _wide(lines[1], px) / PAGE.card_count.size.x
	)
	return Vector2(card_width, card_width * _art.get_height() / _art.get_width()).ceil()


## The card's four corners in screen coordinates, including its lean, for tests.
func corners_on_screen() -> PackedVector2Array:
	var box: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	return get_global_transform() * box


## Text box of each line in card coordinates, before the lean, for tests.
func lines_on_card() -> Array[Rect2]:
	var lines: PackedStringArray = words()
	return [_line_box(lines[0], PAGE.card_name), _line_box(lines[1], PAGE.card_count)]


func _draw() -> void:
	draw_texture_rect(_art, Rect2(Vector2.ZERO, size), false)
	var lines: PackedStringArray = words()
	var boxes: Array[Rect2] = lines_on_card()
	for index: int in lines.size():
		var baseline: Vector2 = boxes[index].position + Vector2(0.0, _font.get_ascent(_px))
		draw_string(
			_font, baseline, lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, _px, ScreenKit.INK
		)


# Text box of `line`: left aligned and vertically centred in `line_room`.
func _line_box(line: String, line_room: Rect2) -> Rect2:
	var line_height: float = _font.get_height(_px)
	var at: Vector2 = line_room.position * size
	at.y += (line_room.size.y * size.y - line_height) / 2.0
	return Rect2(at, Vector2(_wide(line, _px), line_height))


func _wide(line: String, px: int) -> float:
	return _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


# Height above the foot reached by a card of `card_size` once it leans.
func _reach(card_size: Vector2) -> float:
	var lean: float = deg_to_rad(PAGE.card_lean)
	return card_size.y * cos(lean) + card_size.x * sin(lean)
