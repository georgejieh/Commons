class_name SeatPlacard
extends Control
## The landlord's placard on a villager's registration card (ADR 0046): a wooden board
## lettered LANDLORD in the game's own type, hung by a string from the clip that holds the
## portrait to the card, over the portrait's foot. It comes down when the seat is open
## again. Its board is as wide as the word needs at Standard; the word fits down into it,
## never under Standard. It never takes a click.

## The word on the board.
var word: Label = Label.new()
var _desk: DeskTop = TableDesk.DESK
var _board: Texture2D = RoomKit.art(RoomParts.PLACARD)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.text = tr("table.landlord").to_upper()
	word.theme_type_variation = CommonsTheme.EYEBROW
	word.add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
	word.add_theme_color_override("font_outline_color", ScreenKit.INK)
	word.add_theme_constant_override("outline_size", 4)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(word)


## Hangs the board from clip, a point in the card's pixels, centred under it.
func hang(clip: Vector2) -> void:
	var font: Font = word.get_theme_font("font")
	var base: int = CommonsTheme.STYLE.eyebrow_size
	var painted: Rect2 = _desk.placard_board
	var room: float = _desk.placard_words.size.x / painted.size.x
	var standard: float = ceilf(_wide(font, TextSize.least(base)) / room)
	var wide: float = maxf(_desk.placard_width, standard)
	var grown: float = wide / painted.size.x
	var fits: Callable = func(font_size: int) -> bool:
		return _wide(font, font_size) <= _desk.placard_words.size.x * grown
	word.add_theme_font_size_override("font_size", TextSize.fit(base, base, fits))
	var board: Vector2 = painted.size * grown
	position = Vector2(clip.x - board.x / 2.0, clip.y)
	size = Vector2(board.x, _desk.placard_drop + board.y)
	word.position = (
		Vector2(0.0, _desk.placard_drop) + (_desk.placard_words.position - painted.position) * grown
	)
	word.size = _desk.placard_words.size * grown
	pivot_offset = Vector2(board.x / 2.0, 0.0)
	queue_redraw()


## The board's width with its word, for tests.
func board_width() -> float:
	return size.x


func _wide(font: Font, font_size: int) -> float:
	return font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## The string from the clip through the board's two eyelets, then the board.
func _draw() -> void:
	var painted: Rect2 = _desk.placard_board
	var grown: float = size.x / painted.size.x
	var board: Rect2 = Rect2(Vector2(0.0, _desk.placard_drop), painted.size * grown)
	RoomShadow.draw(get_canvas_item(), board, RoomShadow.Kind.HANGS)
	draw_texture_rect_region(_board, board, painted)
	var hook: Vector2 = Vector2(size.x / 2.0, 0.0)
	var eyelets: Vector3 = _desk.placard_eyelets
	for across: float in [eyelets.x, eyelets.y]:
		var tied: Vector2 = Vector2(across - painted.position.x, eyelets.z - painted.position.y)
		draw_line(hook, board.position + tied * grown, _desk.string_ink, 1.5, true)
