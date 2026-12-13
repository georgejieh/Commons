class_name KittyTab
extends Control
## Oxblood cloth tab reading KITTY, drawn behind a card taken from the kitty and standing
## above its top edge. It is never wider than the fan pitch of the fullest hand, so adjacent
## tabs show their whole word. Edge wobble, weave and scuffs grow with the stage.

## Offset of the tab's left edge from the card's left edge, in card pixels.
const LEFT: float = 1.0
## How far the tab stands above the card's top edge, in card pixels.
const STANDS: float = 20.0
## How far the tab runs down behind the card, in card pixels; the card face hides it.
const TUCKED: float = 12.0
## Cloth margin on each side of the word, in card pixels.
const PAD: float = 5.0
## Radius of the tab's two top corners, in card pixels.
const CORNER: float = 4.5
## Points along each rounded corner.
const ARC_STEPS: int = 6
## Font size of the word at the standard text size.
const TYPE: int = 14
## Space left for the next card's edge in the fan, in pixels.
const PITCH_ROOM: float = 2.0
## Offset of the tab's shadow, in card pixels.
const SHADOW: Vector2 = Vector2(1.0, 1.5)
## Opacity of the shadow.
const SHADOW_ALPHA: float = 0.35
## Edge wobble in pixels at stage 0 (x) and at the last stage (y).
const WANDER: Vector2 = Vector2(0.9, 1.1)
## Spacing of the edge wobble points, in card pixels.
const EDGE_STEP: float = 3.0
## How far toward tea brown the cloth is dulled at the last stage.
const DULL: float = 0.3
## Scuffs across the cloth at stage 0 and at the last stage.
const SCUFFS: Vector2i = Vector2i(2, 7)
## Spacing of the cloth's weave threads, in pixels.
const WEAVE: float = 2.5
## Weave thread opacity range: faintest (x) and strongest (y).
const WEAVE_ALPHA: Vector2 = Vector2(0.1, 0.32)
## Seed for the random wear, so a card draws the same each time.
const SEED: int = 6151

## Varies the wear between cards, so several tabs do not look identical.
var salt: int = 0
var _type: int = TYPE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Shows or hides the tab, sized for the current text size and redrawn at the current stage.
func show_on(on: bool, card_salt: int = 0) -> void:
	visible = on
	salt = card_salt
	if not on:
		return
	_type = KittyTab.type_size()
	var box: Rect2 = KittyTab.reach()
	position = box.position
	size = box.size
	queue_redraw()


## The word printed on the tab.
static func word() -> String:
	return TranslationServer.translate("keyword.kitty.name").to_upper()


## Maximum tab width: the fan pitch of the fullest (landlord) hand less PITCH_ROOM.
static func most_wide() -> float:
	var card_count: int = Dealer.HAND_SIZE + Dealer.KITTY_SIZE
	return HandView.pitch(card_count, TableDesk.DESK.hand.size.x) - PITCH_ROOM


## Font size of the word at the current text size, grown only as far as most_wide() allows.
static func type_size() -> int:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var word_text: String = KittyTab.word()
	var fits: Callable = func(font_size: int) -> bool:
		var text_width: float = (
			font.get_string_size(word_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
		return text_width + PAD * 2.0 <= KittyTab.most_wide()
	return TextSize.fit(TYPE, TYPE, fits)


## Tab width at the current text size: the word plus padding, at most most_wide().
static func wide() -> float:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var text_width: float = (
		font.get_string_size(KittyTab.word(), HORIZONTAL_ALIGNMENT_LEFT, -1, type_size()).x
	)
	return minf(ceilf(text_width + PAD * 2.0), KittyTab.most_wide())


## The tab's cloth rectangle without wear, in card pixels, relative to the card.
static func cloth() -> Rect2:
	return Rect2(LEFT, -STANDS, KittyTab.wide(), STANDS + TUCKED)


## Rectangle covered by the tab and its shadow, in card pixels.
static func reach() -> Rect2:
	var box: Rect2 = KittyTab.cloth()
	return box.merge(Rect2(box.position + SHADOW, box.size)).grow(WANDER.y)


## Part of reach() above the card's top edge, in card pixels.
static func shown() -> Rect2:
	var box: Rect2 = KittyTab.reach()
	return Rect2(box.position, Vector2(box.size.x, -box.position.y))


## Cloth colour at wear level `wear_level`: the ledger cover dulled toward tea brown.
static func cloth_colour(wear_level: float) -> Color:
	return TableDesk.DESK.ledger_cover.lerp(BowlGrime.TEA, DULL * wear_level)


## Word colour at wear level `wear_level`: pale paper, faded with wear.
static func word_colour(wear_level: float) -> Color:
	return BowlGrime.faded(ScreenKit.PAPER, wear_level)


func _draw() -> void:
	var wear_level: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + salt
	var box: Rect2 = Rect2(KittyTab.cloth().position - position, KittyTab.cloth().size)
	var edge: PackedVector2Array = worn_edge(box, rng, lerpf(WANDER.x, WANDER.y, wear_level))
	var shadow: PackedVector2Array = []
	for point: Vector2 in edge:
		shadow.append(point + SHADOW)
	draw_colored_polygon(shadow, Color(ScreenKit.INK, SHADOW_ALPHA))
	var colour: Color = KittyTab.cloth_colour(wear_level)
	draw_colored_polygon(edge, colour)
	_draw_weave(box, edge, rng, colour)
	_draw_scuffs(box, edge, rng, wear_level, colour)
	_draw_word(box, wear_level)


## Outline of the tab: rounded top corners, with the other edges wobbling inward by up to
## `wander` pixels at every EDGE_STEP.
static func worn_edge(box: Rect2, rng: RandomNumberGenerator, wander: float) -> PackedVector2Array:
	var corners: PackedVector2Array = []
	for step: int in ARC_STEPS + 1:
		var angle: float = PI + PI / 2.0 * step / ARC_STEPS
		corners.append(box.position + Vector2.ONE * CORNER + Vector2.from_angle(angle) * CORNER)
	for step: int in ARC_STEPS + 1:
		var angle: float = -PI / 2.0 + PI / 2.0 * step / ARC_STEPS
		var middle: Vector2 = Vector2(box.end.x - CORNER, box.position.y + CORNER)
		corners.append(middle + Vector2.from_angle(angle) * CORNER)
	var arcs: int = corners.size()
	corners.append(box.end)
	corners.append(Vector2(box.position.x, box.end.y))
	var points: PackedVector2Array = []
	var center: Vector2 = box.get_center()
	for side: int in corners.size():
		var segment_start: Vector2 = corners[side]
		var segment_end: Vector2 = corners[(side + 1) % corners.size()]
		# Corner arcs stay exact; wobble there would flatten them.
		if side < arcs - 1 and side != ARC_STEPS:
			points.append(segment_start)
			continue
		var steps: int = maxi(ceili(segment_start.distance_to(segment_end) / EDGE_STEP), 1)
		for step: int in steps:
			var at: Vector2 = segment_start.lerp(segment_end, float(step) / steps)
			var stray: float = 0.0 if step == 0 and side < arcs else rng.randf_range(0.0, wander)
			points.append(at + (center - at).normalized() * stray)
	return points


## Draws faint diagonal weave threads of varying opacity, clipped to the cloth outline.
func _draw_weave(
	box: Rect2, edge: PackedVector2Array, rng: RandomNumberGenerator, colour: Color
) -> void:
	var x: float = box.position.x - box.size.y
	while x < box.end.x:
		var thread: Color = Color(
			colour.darkened(0.4), rng.randf_range(WEAVE_ALPHA.x, WEAVE_ALPHA.y)
		)
		var line: PackedVector2Array = [
			Vector2(x, box.position.y), Vector2(x + box.size.y, box.end.y)
		]
		_draw_on_cloth(line, edge, thread)
		x += WEAVE


## Draws short scuffs, darker than the cloth and more of them at higher wear, clipped to the
## outline.
func _draw_scuffs(
	box: Rect2,
	edge: PackedVector2Array,
	rng: RandomNumberGenerator,
	wear_level: float,
	colour: Color
) -> void:
	var scuff: Color = Color(colour.darkened(0.3), 0.4)
	for _scuff: int in roundi(lerpf(SCUFFS.x, SCUFFS.y, wear_level)):
		var at: Vector2 = (
			box.position
			+ Vector2(rng.randf_range(2.0, box.size.x - 2.0), rng.randf_range(2.0, STANDS - 2.0))
		)
		var run: Vector2 = (
			Vector2.from_angle(rng.randf_range(-0.4, 0.4)) * rng.randf_range(2.0, 5.0)
		)
		_draw_on_cloth(PackedVector2Array([at, at + run]), edge, scuff)


## Draws `line` only where it lies inside the `edge` outline.
func _draw_on_cloth(line: PackedVector2Array, edge: PackedVector2Array, ink: Color) -> void:
	for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, edge):
		draw_polyline(part, ink, 1.0)


## Draws the word centred on the part of the tab above the card, by cap height.
func _draw_word(box: Rect2, wear_level: float) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var word_text: String = KittyTab.word()
	var text_width: float = font.get_string_size(word_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _type).x
	var drop: float = WordBox.cap_drop(font, _type)
	var caps: float = font.get_ascent(_type) - drop
	var shown_height: float = STANDS
	var baseline: float = box.position.y + (shown_height + caps) / 2.0
	var text_x: float = box.position.x + (box.size.x - text_width) / 2.0
	draw_string(
		font,
		Vector2(text_x, baseline),
		word_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		_type,
		KittyTab.word_colour(wear_level)
	)
