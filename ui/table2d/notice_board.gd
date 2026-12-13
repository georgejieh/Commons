class_name NoticeBoard
extends HBoxContainer
## The player's Cadres as portrait cards in slot order, with a slot for every Cadre the
## player can hold and cards shrunk to fit the board. A Cadre with run state shows a count
## badge, and one left out of the round by a Confiscation is struck through.

## Opacity of an empty Cadre slot.
const EMPTY_ALPHA: float = 0.22
## Size of a Cadre card at full size, in pixels.
const TILE_SIZE: Vector2 = Vector2(108, 140)
## Gap between cards, in pixels.
const GAP: int = 14
## Minimum gap between cards on a board narrowed to fit its row (see narrow), in pixels.
const LEAST_GAP: int = 8
## Swing angle of a Cadre's card on its pin when it changes a play's score, in radians.
const JIGGLE: float = 0.1
## Scale a Cadre's card swells to when it changes a play's score.
const JIGGLE_SCALE: float = 1.08
## Metadata key holding a card's swing tween.
const SWING_META: StringName = &"notice_board_swing"
## Metadata key holding a card's swell tween.
const SWELL_META: StringName = &"notice_board_swell"
## Font size of the empty line.
const EMPTY_SIZE: int = 18
## Width of the paper outline around the empty line, in pixels.
const EMPTY_HALO: int = 5
## Padding around the empty line on the scrap of paper a pinned board prints it on, in pixels.
const SCRAP: Vector2 = Vector2(16, 8)
## Distance from the top of a pinned card to its pin, in pixels.
const PIN_DOWN: float = 2.0

## Text printed across the slots while no Cadre is held; empty for none.
var empty_line: String = ""
## Draws a pin over each card's top. Set before setup().
var pinned: bool = false

## The cards on the board, in slot order.
var cards: Array[TipHost] = []
## Each slot's Cadre art, in slot order, for tests and tools.
var pictures: Array[TextureRect] = []
var _badges: Array[CadreBadge] = []
var _marks: Array[ConfiscatedMark] = []
var _ids: Array[String] = []
## Maximum size the board may take; zero for no limit, which keeps full-size cards.
var _box: Vector2 = Vector2.ZERO
## Current gap between cards, set by narrow().
var _gap: int = GAP
## Maximum card width, set by narrow(); INF leaves it to the box.
var _widest: float = INF


## Creates `slots` card slots, sized to fit `max_size` when it is given.
func setup(slots: int, max_size: Vector2 = Vector2.ZERO) -> void:
	_box = max_size
	add_theme_constant_override("separation", _gap)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_grow(slots)


## Card size for `slots` slots: full size, or smaller to fit the box with GAP between cards
## and no wider than narrow() allows.
func tile_size(slots: int) -> Vector2:
	return fitted_tile(slots, _widest)


## Card size for `slots` slots no wider than `widest`: full size, or smaller to fit the box
## with GAP between cards.
func fitted_tile(slots: int, widest: float) -> Vector2:
	if _box == Vector2.ZERO or slots <= 0:
		return TILE_SIZE
	var slot_width: float = minf((_box.x - (slots - 1) * GAP) / slots, widest)
	var fit_scale: float = minf(1.0, minf(slot_width / TILE_SIZE.x, _box.y / TILE_SIZE.y))
	return (TILE_SIZE * fit_scale).floor()


## Sets the gap between cards and the maximum card width (INF for what the box allows), for
## a row too short for the board; the cards keep their shape.
func narrow(gap: int, widest: float) -> void:
	if gap == _gap and is_equal_approx(widest, _widest):
		return
	_gap = gap
	_widest = widest
	add_theme_constant_override("separation", _gap)
	for card: TipHost in cards:
		card.custom_minimum_size = tile_size(cards.size())


## Adds slots up to `slots` and sizes every card.
func _grow(slots: int) -> void:
	while cards.size() < slots:
		var card: TipHost = TipHost.new()
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card.add_theme_stylebox_override("panel", ScreenKit.paper_style(6))
		var picture: TextureRect = TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(picture)
		var badge: CadreBadge = CadreBadge.new()
		card.add_child(badge)
		var mark: ConfiscatedMark = ConfiscatedMark.new()
		card.add_child(mark)
		_marks.append(mark)
		if pinned:
			var pin_head: Control = Control.new()
			pin_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pin_head.draw.connect(_draw_pin.bind(pin_head))
			card.add_child(pin_head)
		add_child(card)
		cards.append(card)
		pictures.append(picture)
		_badges.append(badge)
	for card: TipHost in cards:
		card.custom_minimum_size = tile_size(cards.size())


## Number of slots on the board.
func slot_count() -> int:
	return cards.size()


## Screen position of the middle of a slot's card.
func slot_center(index: int) -> Vector2:
	var card: TipHost = cards[clampi(index, 0, cards.size() - 1)]
	return card.global_position + card.size / 2.0


## Swells a slot's card, for example when a Cadre is added to it.
func pulse_slot(index: int) -> void:
	if index >= 0 and index < cards.size():
		UiMotion.pulse(cards[index])


## Called when a held Cadre fires: its card swells and its badge shows its count, or the
## `amount` it paid if it keeps no count.
func fired(controller: RunController, cadre_id: String, amount: int) -> void:
	var index: int = _ids.find(cadre_id)
	if index < 0:
		return
	var count: String = controller.items.cadre_standing(cadre_id).count
	_badges[index].show_count(count if not count.is_empty() else "+%d" % amount)
	pulse_slot(index)


## Called when a held Cadre changes a play's score: its card jiggles for `seconds` (unless
## motion is reduced) and its count updates. Returns the card's screen rect, or an empty
## rect if the Cadre is not on the board.
func jiggle(controller: RunController, cadre_id: String, seconds: float) -> Rect2:
	var index: int = _ids.find(cadre_id)
	if index < 0 or not is_visible_in_tree():
		return Rect2()
	var card: TipHost = cards[index]
	var count: String = controller.items.cadre_standing(cadre_id).count
	if not count.is_empty():
		_badges[index].show_count(count)
	if not UiMotion.reduced() and seconds > 0.0:
		card.pivot_offset = card.size / 2.0
		var wobble: Tween = UiMotion.hold(card, SWING_META, card.create_tween())
		wobble.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var swings: Array[float] = [JIGGLE, -JIGGLE * 0.7, JIGGLE * 0.4, 0.0]
		for angle: float in swings:
			wobble.tween_property(card, "rotation", angle, seconds / swings.size())
		var swell: Tween = UiMotion.hold(card, SWELL_META, card.create_tween())
		swell.tween_property(card, "scale", Vector2.ONE * JIGGLE_SCALE, seconds * 0.3)
		swell.tween_property(card, "scale", Vector2.ONE, seconds * 0.7)
	return card.get_global_rect()


## Strikes a slot's card out for the round; `animate` stamps the mark on.
func strike(index: int, animate: bool) -> void:
	if index >= 0 and index < _marks.size():
		_marks[index].strike(animate)


## True while a slot's card is struck out, for tests.
func is_struck(index: int) -> bool:
	return _marks[index].visible


## The count text a slot's card shows, for tests.
func count_at(index: int) -> String:
	return _badges[index].count()


## Shows the Cadres the run holds, each with its name and rules as a tooltip.
func show_cadres(controller: RunController) -> void:
	_grow(controller.figures.cadre_slots())
	var cadre_ids: Array[String] = controller.run.held_cadres()
	var confiscated: Array[String] = controller.items.confiscated_cadres()
	_ids = cadre_ids
	for index: int in cards.size():
		var is_held: bool = index < cadre_ids.size()
		# An empty slot is faint so it does not draw the eye.
		cards[index].modulate.a = 1.0 if is_held else EMPTY_ALPHA
		var is_confiscated: bool = is_held and confiscated.has(cadre_ids[index])
		if is_confiscated and not _marks[index].visible:
			_marks[index].strike(false)
		_marks[index].visible = is_confiscated
		if is_held:
			var title: String = tr("modifier.%s.name" % cadre_ids[index])
			var rule: String = ScreenKit.rule_text(controller, cadre_ids[index])
			if is_confiscated:
				rule = tr("table.confiscated_tip") + " " + rule
			cards[index].set_tip(title, rule)
		else:
			cards[index].set_tip("", "")
		pictures[index].texture = ScreenKit.cadre_art(cadre_ids[index]) if is_held else null
		var is_bare: bool = is_held and not ScreenKit.ART.has_cadre(cadre_ids[index])
		_badges[index].show_name(tr("modifier.%s.name" % cadre_ids[index]) if is_bare else "")
		_badges[index].show_count(
			controller.items.cadre_standing(cadre_ids[index]).count if is_held else ""
		)
	queue_redraw()


## True while the board shows its empty line, for tests.
func shows_empty_line() -> bool:
	return _ids.is_empty() and not empty_line.is_empty()


func _draw() -> void:
	if not shows_empty_line():
		return
	var font: Font = get_theme_default_font()
	var px: int = TextSize.px(EMPTY_SIZE)
	var text_width: float = font.get_string_size(empty_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var text_position: Vector2 = Vector2(
		(size.x - text_width) / 2.0, size.y / 2.0 + font.get_ascent(px) * 0.4
	)
	var halo: Color = RoomKit.paper() if pinned else CampaignPaper.paper(BowlGrime.wear())
	if pinned:
		var text_height: float = font.get_height(px)
		var scrap_centre: Vector2 = Vector2(
			size.x / 2.0, text_position.y - font.get_ascent(px) + text_height / 2.0
		)
		var scrap: Rect2 = Rect2(scrap_centre, Vector2.ZERO).grow_individual(
			text_width / 2.0 + SCRAP.x,
			text_height / 2.0 + SCRAP.y,
			text_width / 2.0 + SCRAP.x,
			text_height / 2.0 + SCRAP.y
		)
		RoomShadow.draw(get_canvas_item(), scrap, RoomShadow.Kind.HANGS)
		CampaignPaper.scrap(self, scrap, BowlGrime.wear(), halo)
		RoomKit.pin(get_canvas_item(), Vector2(scrap.get_center().x, scrap.position.y + PIN_DOWN))
	draw_string_outline(
		font, text_position, empty_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, EMPTY_HALO, halo
	)
	draw_string(font, text_position, empty_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ScreenKit.INK)


func _draw_pin(pin_head: Control) -> void:
	var card: Control = pin_head.get_parent()
	var pin_position: Vector2 = Vector2(card.size.x / 2.0, PIN_DOWN) - pin_head.position
	RoomKit.pin(pin_head.get_canvas_item(), pin_position)
