class_name SeatPlacard
extends Control
## The landlord's placard on a villager's registration card (ADR 0046): a wooden board
## lettered LANDLORD in the game's own type, tacked to the card in the role line's place,
## beside the portrait and clear of it, while the role line steps aside. It comes down
## when the seat is open again. Its board is as wide as the word needs at Standard; the
## word fits down into it, never under Standard. It never takes a click.

## The word on the board.
var word: Label = Label.new()
var _desk: DeskTop = TableDesk.DESK
var _board: Texture2D = RoomKit.art(RoomParts.PLACARD)
## How much taller the role line stands than its type while the board needs the room.
var _grown: float = 0.0
## The card's height when the role line last grew or shrank: until the card stands at a
## new height the room it gives is not yet measured, so the line is not grown again.
var _card_was: float = -1.0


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


## Lays the board in role's place on card, its top placard_under_count under the count's
## baseline and inside the card's red rule, squashed as far as placard_least to fit; while
## it is on, info, the name and the count, rises as far as placard_lift where it would
## still cross the rule, and past that the role line under the board stands taller, so the
## card does.
func lay_in(card: Control, info: Control, count: Label, role: Label) -> void:
	var to_card: Transform2D = card.get_global_transform().affine_inverse()
	var lifted: float = -info.position.y
	var at: Vector2 = to_card * role.get_global_position() + Vector2(0.0, lifted)
	var px: int = count.get_theme_font_size("font_size")
	var base: float = (to_card * count.get_global_position()).y + lifted
	base += count.get_theme_font("font").get_ascent(px)
	var top: float = base + _desk.placard_under_count
	var foot: float = card.size.y - _desk.card_rule.w - _desk.placard_rule_gap
	var short: float = lay(Vector2(at.x, top), foot - top)
	var on: bool = modulate.a > 0.5
	var lift: float = minf(short, _desk.placard_lift) if on else 0.0
	if lift > 0.0:
		lay(Vector2(at.x, top - lift), foot - top + lift)
	info.position.y = -lift
	var grown: float = 0.0
	if on:
		grown = _grown
		if not is_equal_approx(card.size.y, _card_was):
			grown = maxf(_grown + short - lift, 0.0)
	if not is_equal_approx(grown, _grown):
		_grown = grown
		_card_was = card.size.y if on else -1.0
		var px_role: int = role.get_theme_font_size("font_size")
		var line: float = role.get_theme_font("font").get_height(px_role)
		role.custom_minimum_size.y = line + grown if grown > 0.0 else 0.0


## Lays the board with its top left corner at, a point in the card's pixels, at most room
## tall: squashed down to placard_least of its painted height, its word kept, the word's
## box squashed with it. Says how much taller than room it still stands.
func lay(at: Vector2, room: float = INF) -> float:
	var font: Font = word.get_theme_font("font")
	var base: int = CommonsTheme.STYLE.eyebrow_size
	var painted: Rect2 = _desk.placard_board
	var share: float = _desk.placard_words.size.x / painted.size.x
	var standard: float = ceilf(_wide(font, TextSize.least(base)) / share)
	var wide: float = maxf(_desk.placard_width, standard)
	var grown: float = wide / painted.size.x
	var fits: Callable = func(font_size: int) -> bool:
		return _wide(font, font_size) <= _desk.placard_words.size.x * grown
	word.add_theme_font_size_override("font_size", TextSize.fit(base, base, fits))
	var natural: float = painted.size.y * grown
	var least: float = natural * _desk.placard_least
	var board: Vector2 = Vector2(painted.size.x * grown, clampf(room, least, natural))
	var squash: Vector2 = Vector2(grown, board.y / painted.size.y)
	position = at
	size = board
	word.position = (_desk.placard_words.position - painted.position) * squash
	word.size = _desk.placard_words.size * squash
	pivot_offset = board / 2.0
	queue_redraw()
	return maxf(least - room, 0.0)


## The board's width with its word, for tests.
func board_width() -> float:
	return size.x


func _wide(font: Font, font_size: int) -> float:
	return font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## The board, its shadow on the card, and a tack through each of its eyelets.
func _draw() -> void:
	var painted: Rect2 = _desk.placard_board
	var grown: Vector2 = size / painted.size
	var board: Rect2 = Rect2(Vector2.ZERO, size)
	RoomShadow.draw(get_canvas_item(), board, RoomShadow.Kind.HANGS)
	draw_texture_rect_region(_board, board, painted)
	var eyelets: Vector3 = _desk.placard_eyelets
	for across: float in [eyelets.x, eyelets.y]:
		var tack: Vector2 = Vector2(across - painted.position.x, eyelets.z - painted.position.y)
		draw_circle(tack * grown, 3.0, _desk.tack_ink)
		draw_circle(tack * grown - Vector2(0.8, 0.8), 1.2, Color(1.0, 0.9, 0.7, 0.5))
