class_name SeatPlacard
extends Control
## The LANDLORD placard on a villager's card: a board in the role row's band, clear of the
## card fan, with its left edge on the name's. It is wide enough for the word at the chosen
## text size and ignores clicks.

static var _face: FontVariation = null

## The word label on the board.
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


## Makes `role` fill the role row's band: band_height() tall with the line vertically
## centred, so every card's band is the same size.
static func band(role: Label) -> Label:
	role.custom_minimum_size.y = band_height()
	role.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return role


## Returns the band height at the current text size: DeskTop.role_band at Standard, with the
## line's part growing with the text and role_room fixed.
static func band_height() -> float:
	var desk: DeskTop = TableDesk.DESK
	return roundf(desk.role_room + (desk.role_band - desk.role_room) * TextSize.factor())


## Returns the board width at the current text size: wide enough for the word, but at least
## placard_width.
static func board_wide() -> float:
	var desk: DeskTop = TableDesk.DESK
	if _face == null:
		_face = CommonsTheme.tracked()
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var text: String = TranslationServer.translate("table.landlord").to_upper()
	var words_share: float = desk.placard_words.size.x / desk.placard_board.size.x
	var text_width: float = _face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return maxf(desk.placard_width, ceilf(text_width / words_share))


## Places the board in the role row's band of `card`. Its left edge is at the first letter
## of `named`; it is centred on where the role line's capitals sit; and its height keeps the
## top `role_gap` below `fan`, the shadow `placard_rule_clear` inside the card's red rule,
## and the board inside the band.
func lay_in(card: Control, role: Label, fan: BackFan, named: Label) -> void:
	var to_card: Transform2D = card.get_global_transform().affine_inverse()
	var role_rect: Rect2 = to_card * role.get_global_rect()
	var fan_bottom: float = (to_card * fan.get_global_rect()).end.y + fan.overhang()
	var top: float = maxf(role_rect.position.y, ceilf(fan_bottom + _desk.role_gap))
	var cast: float = _desk.placard_shadow.x + _desk.placard_shadow.y
	var rule_top: float = card.size.y - _desk.card_rule.w - _desk.placard_rule_clear - cast
	var bottom: float = minf(role_rect.end.y, floorf(rule_top))
	var font: Font = role.get_theme_font("font")
	var px: int = role.get_theme_font_size("font_size")
	var drop_height: float = WordBox.cap_drop(font, px)
	var caps_middle: float = role_rect.get_center().y - font.get_height(px) / 2.0
	caps_middle += drop_height + (font.get_ascent(px) - drop_height) / 2.0
	var half_height: float = minf(caps_middle - top, bottom - caps_middle)
	var face: Font = named.get_theme_font("font")
	var ink_offset: float = (
		WordBox.bearings(face, named.get_theme_font_size("font_size"), named.text.left(1)).x
	)
	var left: float = (to_card * named.get_global_position()).x + ink_offset
	lay(Vector2(left, caps_middle - half_height), half_height * 2.0)


## Places the board with its top left corner at `top_left` (card pixels) and `height`
## pixels tall, board_wide() wide. The word's capitals are fitted into the board's lettering
## area and centred.
func lay(top_left: Vector2, height: float) -> void:
	var font: Font = word.get_theme_font("font")
	var base: int = CommonsTheme.STYLE.eyebrow_size
	var painted: Rect2 = _desk.placard_board
	var full_width: float = board_wide()
	var squash: Vector2 = Vector2(full_width, height) / painted.size
	var room: Vector2 = _desk.placard_words.size * squash
	var fits: Callable = func(font_size: int) -> bool:
		return _wide(font, font_size) <= room.x and _caps(font, font_size).y <= room.y
	var px: int = TextSize.fit(base, base, fits)
	word.add_theme_font_size_override("font_size", px)
	position = top_left
	size = Vector2(full_width, height)
	var word_offset: Vector2 = (_desk.placard_words.position - painted.position) * squash
	var caps: Vector2 = _caps(font, px)
	word.size = Vector2(room.x, font.get_height(px))
	word.position = Vector2(word_offset.x, word_offset.y + (room.y - caps.y) / 2.0 - caps.x)
	pivot_offset = size / 2.0
	queue_redraw()


## Returns the board's width. Used by tests.
func board_width() -> float:
	return size.x


## Returns the board's shadow rect on screen. Used by tests.
func shadow_rect() -> Rect2:
	var cast: Vector2 = _desk.placard_shadow
	return Rect2(global_position + Vector2(cast.y, cast.x), size).grow(cast.y)


## Returns the capitals' extent at `font_size`: x is the offset below the line's top, y is
## the height. The word is all capitals, so nothing hangs below the baseline.
func _caps(font: Font, font_size: int) -> Vector2:
	var drop_height: float = WordBox.cap_drop(font, font_size)
	return Vector2(drop_height, font.get_ascent(font_size) - drop_height)


func _wide(font: Font, font_size: int) -> float:
	return font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Draws the board, its shadow (darker with wear) and a tack through each eyelet.
func _draw() -> void:
	var painted: Rect2 = _desk.placard_board
	var board_scale: Vector2 = size / painted.size
	var board_rect: Rect2 = Rect2(Vector2.ZERO, size)
	var shade_color: Color = RoomKit.ROOM.shadow
	_shade.shadow_color = Color(
		shade_color, minf(shade_color.a + RoomShadow.WORN * BowlGrime.wear(), 1.0)
	)
	_shade.shadow_size = roundi(_desk.placard_shadow.y)
	# Cast right and down so the shadow does not extend left of the board's edge.
	var cast: Vector2 = Vector2(_desk.placard_shadow.y, _desk.placard_shadow.x)
	_shade.draw(get_canvas_item(), Rect2(cast, size))
	draw_texture_rect_region(_board, board_rect, painted)
	var eyelets: Vector3 = _desk.placard_eyelets
	for eyelet_x: float in [eyelets.x, eyelets.y]:
		var tack: Vector2 = Vector2(eyelet_x - painted.position.x, eyelets.z - painted.position.y)
		draw_circle(tack * board_scale, 3.0, _desk.tack_ink)
		draw_circle(tack * board_scale - Vector2(0.8, 0.8), 1.2, Color(1.0, 0.9, 0.7, 0.5))
