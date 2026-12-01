class_name FileStamp
extends Control
## The family's file on the title (ADR 0022, ADR 0045): while the profile's file holds an
## entry, its card stands on the signpost's top, its foot tucked behind the first board. It
## is a painted manila file card chopped in red (RoomParts.FILE_CARD) at the stage the art
## shows: yellowed and thumbed at stage 0, and later stained and torn, its chop gone dull
## and its wheat blighted. The household's file and how many entries it holds are typed on
## it in ink, on the calm the card keeps at every stage, so they are read at every stage.
## The card is drawn whole at the size its words need, which the text size sets while the
## card stays under the sun, and leans a little. It takes no input.

## Where the card's lines stand on it, and how it is set.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")

var _entries: int = 0
var _art: Texture2D = null
var _font: Font = ScreenKit.TYPEWRITER_BOLD
## The size its words are set at.
var _px: int = TextSize.px(PAGE.card_size)


func _init(entries: int = 0) -> void:
	_entries = entries
	_art = RoomKit.art(RoomParts.FILE_CARD)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Stands the card with the left end of its foot at a point of its parent, its words as
## large as the chosen text size asks while its top stays under ceiling, a row of its
## parent, and never under Standard.
func stand(foot: Vector2, ceiling: float) -> void:
	var fits: Callable = func(px: int) -> bool: return foot.y - _reach(extent(px)) >= ceiling
	_px = TextSize.fit(PAGE.card_size, PAGE.card_size, fits)
	size = extent(_px)
	position = foot - Vector2(0.0, size.y)
	pivot_offset = Vector2(0.0, size.y)
	rotation_degrees = -PAGE.card_lean
	queue_redraw()


## The card's two lines: the file's name and its count of entries.
func words() -> PackedStringArray:
	return [tr("file.stamp.name"), Strings.count("file.stamp.entries", _entries)]


## The size the card's words are set at, for tests.
func words_px() -> int:
	return _px


## How large the card is drawn for words of a size: as wide as its longer line needs in
## the room the art gives it, and as tall as the art then is.
func extent(px: int) -> Vector2:
	var lines: PackedStringArray = words()
	var wide: float = maxf(
		_wide(lines[0], px) / PAGE.card_name.size.x, _wide(lines[1], px) / PAGE.card_count.size.x
	)
	return Vector2(wide, wide * _art.get_height() / _art.get_width()).ceil()


## The card's four corners on the screen, as it leans, for tests.
func corners_on_screen() -> PackedVector2Array:
	var box: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	return get_global_transform() * box


## Where each line's words stand on the screen, for tests: their boxes before the lean.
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


## The box of a line's words: set left in its room on the card, in the middle of its height.
func _line_box(line: String, room: Rect2) -> Rect2:
	var tall: float = _font.get_height(_px)
	var at: Vector2 = room.position * size
	at.y += (room.size.y * size.y - tall) / 2.0
	return Rect2(at, Vector2(_wide(line, _px), tall))


func _wide(line: String, px: int) -> float:
	return _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## How far over the left end of its foot a card of a size reaches as it leans.
func _reach(card: Vector2) -> float:
	var lean: float = deg_to_rad(PAGE.card_lean)
	return card.y * cos(lean) + card.x * sin(lean)
