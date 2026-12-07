class_name SeatPlacard
extends Control
## The landlord's placard on a villager's registration card (ADR 0046): a wooden board
## lettered LANDLORD in the game's own type, tacked to the card in the role row's band
## clear of the fan, its left edge on the name's, while the role line steps aside. Its
## shadow lies close under it, inside the card's red rule. It comes down when the seat is
## open again. Its board is as wide as the word needs at the chosen text size, so the
## word is never smaller than the other card's role line. It never takes a click.

static var _face: FontVariation = null

## The word on the board.
var word: Label = Label.new()
var _desk: DeskTop = TableDesk.DESK
var _board: Texture2D = RoomKit.art(RoomParts.PLACARD)
var _shade: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.text = tr("table.landlord").to_upper()
	word.theme_type_variation = CommonsTheme.EYEBROW
	word.add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
	word.add_theme_color_override("font_outline_color", ScreenKit.INK)
	word.add_theme_constant_override("outline_size", 4)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(word)
	_shade.bg_color = Color.TRANSPARENT
	_shade.set_corner_radius_all(2)


## Makes role the role row's band, the same on every card whatever it holds or how far
## its line is fitted down: band_height() tall, its line centred in it.
static func band(role: Label) -> Label:
	role.custom_minimum_size.y = band_height()
	role.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return role


## The role row's band at the text size: DeskTop.role_band at Standard, its line's share
## grown with the text and its role_room kept.
static func band_height() -> float:
	var desk: DeskTop = TableDesk.DESK
	return roundf(desk.role_room + (desk.role_band - desk.role_room) * TextSize.factor())


## How wide the placard's board is at the text size: as wide as its word needs at the
## chosen size, so it is never smaller than the other card's role line, or placard_width.
static func board_wide() -> float:
	var desk: DeskTop = TableDesk.DESK
	if _face == null:
		_face = CommonsTheme.tracked()
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var text: String = TranslationServer.translate("table.landlord").to_upper()
	var lettering: float = desk.placard_words.size.x / desk.placard_board.size.x
	var across: float = _face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return maxf(desk.placard_width, ceilf(across / lettering))


## Lays the board in role, the role row's band, on card: its left edge on the ink of
## named's first letter, its middle where a role line's capitals stand in the band, as on
## the other card, and as tall as keeps its top role_gap under fan's foot as drawn, its
## shadow placard_rule_clear inside the card's red rule, and it in the band.
func lay_in(card: Control, role: Label, fan: BackFan, named: Label) -> void:
	var to_card: Transform2D = card.get_global_transform().affine_inverse()
	var row: Rect2 = to_card * role.get_global_rect()
	var foot: float = (to_card * fan.get_global_rect()).end.y + fan.overhang()
	var top: float = maxf(row.position.y, ceilf(foot + _desk.role_gap))
	var cast: float = _desk.placard_shadow.x + _desk.placard_shadow.y
	var rule_foot: float = card.size.y - _desk.card_rule.w - _desk.placard_rule_clear - cast
	var bottom: float = minf(row.end.y, floorf(rule_foot))
	var font: Font = role.get_theme_font("font")
	var px: int = role.get_theme_font_size("font_size")
	var drop: float = WordBox.cap_drop(font, px)
	var middle: float = row.get_center().y - font.get_height(px) / 2.0
	middle += drop + (font.get_ascent(px) - drop) / 2.0
	var half: float = minf(middle - top, bottom - middle)
	var face: Font = named.get_theme_font("font")
	var ink: float = (
		WordBox.bearings(face, named.get_theme_font_size("font_size"), named.text.left(1)).x
	)
	var left: float = (to_card * named.get_global_position()).x + ink
	lay(Vector2(left, middle - half), half * 2.0)


## Lays the board with its top left corner at, a point in the card's pixels, tall pixels
## high: board_wide() wide, squashed to that height, its word's capitals fitted into its
## board's lettering room and centred in it.
func lay(at: Vector2, tall: float) -> void:
	var font: Font = word.get_theme_font("font")
	var base: int = CommonsTheme.STYLE.eyebrow_size
	var painted: Rect2 = _desk.placard_board
	var wide: float = board_wide()
	var squash: Vector2 = Vector2(wide, tall) / painted.size
	var room: Vector2 = _desk.placard_words.size * squash
	var fits: Callable = func(font_size: int) -> bool:
		return _wide(font, font_size) <= room.x and _caps(font, font_size).y <= room.y
	var px: int = TextSize.fit(base, base, fits)
	word.add_theme_font_size_override("font_size", px)
	position = at
	size = Vector2(wide, tall)
	var lettering: Vector2 = (_desk.placard_words.position - painted.position) * squash
	var caps: Vector2 = _caps(font, px)
	word.size = Vector2(room.x, font.get_height(px))
	word.position = Vector2(lettering.x, lettering.y + (room.y - caps.y) / 2.0 - caps.x)
	pivot_offset = size / 2.0
	queue_redraw()


## The board's width with its word, for tests.
func board_width() -> float:
	return size.x


## The board's shadow on the card as drawn, on screen, for tests.
func shadow_rect() -> Rect2:
	var cast: Vector2 = _desk.placard_shadow
	return Rect2(global_position + Vector2(cast.y, cast.x), size).grow(cast.y)


## Where the word's capitals stand in its line at font_size: how far under the line's top
## (x) and how tall (y). The word is all capitals, so nothing hangs under them.
func _caps(font: Font, font_size: int) -> Vector2:
	var drop: float = WordBox.cap_drop(font, font_size)
	return Vector2(drop, font.get_ascent(font_size) - drop)


func _wide(font: Font, font_size: int) -> float:
	return font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## The board, its shadow close under it on the card, darker as the village wears, and a
## tack through each of its eyelets.
func _draw() -> void:
	var painted: Rect2 = _desk.placard_board
	var grown: Vector2 = size / painted.size
	var board: Rect2 = Rect2(Vector2.ZERO, size)
	var shade: Color = RoomKit.ROOM.shadow
	_shade.shadow_color = Color(shade, minf(shade.a + RoomShadow.WORN * BowlGrime.wear(), 1.0))
	_shade.shadow_size = roundi(_desk.placard_shadow.y)
	# Cast right and down, so nothing of it stands left of the board's edge on the name's.
	var cast: Vector2 = Vector2(_desk.placard_shadow.y, _desk.placard_shadow.x)
	_shade.draw(get_canvas_item(), Rect2(cast, size))
	draw_texture_rect_region(_board, board, painted)
	var eyelets: Vector3 = _desk.placard_eyelets
	for across: float in [eyelets.x, eyelets.y]:
		var tack: Vector2 = Vector2(across - painted.position.x, eyelets.z - painted.position.y)
		draw_circle(tack * grown, 3.0, _desk.tack_ink)
		draw_circle(tack * grown - Vector2(0.8, 0.8), 1.2, Color(1.0, 0.9, 0.7, 0.5))
