class_name KittyTab
extends Control
## The mark of a card the player took from the kitty as landlord: a tab of the Work Points
## ledger's oxblood cover cloth tucked behind the card, standing up past its top edge at
## the left, where no card of a fanned hand covers anything, with the word KITTY on it in
## the pale cream of the office's heavy stamps, small capitals in the interface's condensed
## face. Dark cloth on the poster's pale sky and pale letters on dark cloth, it says its own
## name in grayscale too, so it needs no tip; it is darker than the vermilion that means a
## signal and has no gold. Drawn behind the card's face as its child, it turns with the card
## in the fan, rises with it when the card is picked and lands with it on the pile. It is
## never wider than the fan's pitch in the fullest hand less 2 px, so two kitty cards side
## by side each show their whole word; the word grows with the text size only as far as
## that allows. Nothing in the village is new (art/STYLE.md): at stage 0 the cloth's two
## free corners are worn round, its top edge wanders by a pixel or so, seeded by the card so
## it holds still, a weave of threads of uneven strength runs over it, it is scuffed and one
## corner is rubbed thin, and each stage dulls it toward tea brown, scuffs it more and rubs
## the corner further. Every mark of wear keeps to the cloth (fix 19: weave and rubbing
## painted past the rounded corners, and the tab read as a square badge).

## How far in from the card's left edge the tab's left edge stands, in card pixels.
const LEFT: float = 1.0
## How far the tab stands clear above the card's top edge, in card pixels.
const STANDS: float = 20.0
## How far down behind the card the tab runs, in card pixels; the card's face hides it.
const TUCKED: float = 12.0
## The cloth beside the word at each side, in card pixels.
const PAD: float = 5.0
## The radius of the tab's two free corners, at its top, in card pixels.
const CORNER: float = 3.5
## The word's type at Standard: TextSize's least, so its capitals stand about 11 px.
const TYPE: int = 14
## The room the tab leaves the next card's edge in the fan, in pixels.
const PITCH_ROOM: float = 2.0
## How far the tab's shadow falls, down and to the right, in card pixels.
const SHADOW: Vector2 = Vector2(1.0, 1.5)
## The shadow's ink.
const SHADOW_ALPHA: float = 0.35
## How far the tab's edge wanders off true at stage 0 (x) and at the last stage (y), in px.
const WANDER: Vector2 = Vector2(0.9, 1.1)
## Between the points the edge wanders at, in card pixels.
const EDGE_STEP: float = 3.0
## How far toward tea brown the cloth is dulled at the last stage.
const DULL: float = 0.3
## How much the rubbed corner shows the board under the cloth, at stage 0 and at the last.
const RUB: Vector2 = Vector2(0.25, 0.55)
## The rubbed patch's radius at stage 0 and at the last stage, in card pixels; with RUB_IN
## it stays inside PAD, off the word.
const RUB_SIZE: Vector2 = Vector2(2.4, 3.4)
## How far in from its corner the rubbed patch's middle stands, each way, in card pixels.
const RUB_IN: float = 1.0
## Scuffs across the cloth at stage 0 and at the last stage.
const SCUFFS: Vector2i = Vector2i(2, 7)
## The cloth's weave: a faint darker thread every this many pixels.
const WEAVE: float = 2.5
## A weave thread's strength, the faintest (x) and the strongest (y), each drawn between.
const WEAVE_ALPHA: Vector2 = Vector2(0.1, 0.32)
## Seeds the tab's random wear, so a card draws the same each time.
const SEED: int = 6151

## Varies the wear from card to card, so three tabs are not one stamp repeated.
var salt: int = 0
var _type: int = TYPE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Tucks the tab behind the card, or takes it out, sized for the text size and drawn again
## at the stage the art shows now.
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


## The tab's word, as printed on it.
static func word() -> String:
	return TranslationServer.translate("keyword.kitty.name").to_upper()


## The widest a tab may be: the fan's pitch in the fullest hand, the landlord's, less
## PITCH_ROOM, so the next card never covers a tab beside it.
static func most_wide() -> float:
	var most: int = Dealer.HAND_SIZE + Dealer.KITTY_SIZE
	return HandView.pitch(most, TableDesk.DESK.hand.size.x) - PITCH_ROOM


## The word's type at the text size now: grown with it as far as the tab's bound allows.
static func type_size() -> int:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var said: String = KittyTab.word()
	var fits: Callable = func(font_size: int) -> bool:
		var across: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		return across + PAD * 2.0 <= KittyTab.most_wide()
	return TextSize.fit(TYPE, TYPE, fits)


## How wide the tab is at the text size now: the word and its pads, never past most_wide.
static func wide() -> float:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var across: float = (
		font.get_string_size(KittyTab.word(), HORIZONTAL_ALIGNMENT_LEFT, -1, type_size()).x
	)
	return minf(ceilf(across + PAD * 2.0), KittyTab.most_wide())


## The tab's cloth, untouched by wear, in card pixels: standing above the card's top edge,
## its foot tucked behind the card.
static func cloth() -> Rect2:
	return Rect2(LEFT, -STANDS, KittyTab.wide(), STANDS + TUCKED)


## The box the tab and its shadow cover, in card pixels, for the layout tests.
static func reach() -> Rect2:
	var box: Rect2 = KittyTab.cloth()
	return box.merge(Rect2(box.position + SHADOW, box.size)).grow(WANDER.y)


## The part of the tab that shows, standing above the card's top edge, with its shadow, in
## card pixels, for the layout tests.
static func shown() -> Rect2:
	var box: Rect2 = KittyTab.reach()
	return Rect2(box.position, Vector2(box.size.x, -box.position.y))


## The cloth's colour at wear worn: the ledger cover's oxblood dulled toward tea brown.
static func cloth_colour(worn: float) -> Color:
	return TableDesk.DESK.ledger_cover.lerp(BowlGrime.TEA, DULL * worn)


## The word's colour at wear worn: the heavy stamps' pale cream, faded as print is.
static func word_colour(worn: float) -> Color:
	return BowlGrime.faded(ScreenKit.PAPER, worn)


func _draw() -> void:
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + salt
	var box: Rect2 = Rect2(KittyTab.cloth().position - position, KittyTab.cloth().size)
	var edge: PackedVector2Array = _worn_edge(box, rng, lerpf(WANDER.x, WANDER.y, worn))
	var shadow: PackedVector2Array = []
	for point: Vector2 in edge:
		shadow.append(point + SHADOW)
	draw_colored_polygon(shadow, Color(ScreenKit.INK, SHADOW_ALPHA))
	var colour: Color = KittyTab.cloth_colour(worn)
	draw_colored_polygon(edge, colour)
	_draw_weave(box, edge, rng, colour)
	_draw_rubbed(box, edge, rng, worn, colour)
	_draw_word(box, worn)


## The tab's outline, its two top corners rounded, every point wandering a little inward
## off true, a point every EDGE_STEP pixels.
static func _worn_edge(box: Rect2, rng: RandomNumberGenerator, wander: float) -> PackedVector2Array:
	var round_top: PackedVector2Array = []
	var arc: int = 4
	for step: int in arc + 1:
		var angle: float = PI + PI / 2.0 * step / arc
		round_top.append(box.position + Vector2.ONE * CORNER + Vector2.from_angle(angle) * CORNER)
	for step: int in arc + 1:
		var angle: float = -PI / 2.0 + PI / 2.0 * step / arc
		var middle: Vector2 = Vector2(box.end.x - CORNER, box.position.y + CORNER)
		round_top.append(middle + Vector2.from_angle(angle) * CORNER)
	var corners: PackedVector2Array = round_top
	corners.append(box.end)
	corners.append(Vector2(box.position.x, box.end.y))
	var made: PackedVector2Array = []
	var middle_of: Vector2 = box.get_center()
	for side: int in corners.size():
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % corners.size()]
		var steps: int = maxi(ceili(from.distance_to(to) / EDGE_STEP), 1)
		for step: int in steps:
			var at: Vector2 = from.lerp(to, float(step) / steps)
			made.append(at + (middle_of - at).normalized() * rng.randf_range(0.0, wander))
	return made


## The bookcloth's weave: faint darker threads on the slant across the tab, each of its
## own strength, cut to the cloth's outline.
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


## One corner, the card's own, rubbed thin to the board under the cloth, and scuffs across
## it, more of each as the stage wears it, all cut to the cloth's outline.
func _draw_rubbed(
	box: Rect2, edge: PackedVector2Array, rng: RandomNumberGenerator, worn: float, colour: Color
) -> void:
	var at_left: bool = rng.randf() < 0.5
	var corner: Vector2 = Vector2(
		box.position.x + RUB_IN if at_left else box.end.x - RUB_IN, box.position.y + RUB_IN
	)
	var radius: float = lerpf(RUB_SIZE.x, RUB_SIZE.y, worn)
	var patch: PackedVector2Array = []
	for step: int in 12:
		patch.append(corner + Vector2.from_angle(TAU * step / 12.0) * radius)
	var rubbed: Color = Color(BowlGrime.CLAY, lerpf(RUB.x, RUB.y, worn))
	for part: PackedVector2Array in Geometry2D.intersect_polygons(patch, edge):
		draw_colored_polygon(part, rubbed)
	var scuff: Color = Color(colour.lightened(0.3), 0.4)
	for _scuff: int in roundi(lerpf(SCUFFS.x, SCUFFS.y, worn)):
		var at: Vector2 = (
			box.position
			+ Vector2(rng.randf_range(2.0, box.size.x - 2.0), rng.randf_range(2.0, STANDS - 2.0))
		)
		var run: Vector2 = (
			Vector2.from_angle(rng.randf_range(-0.4, 0.4)) * rng.randf_range(2.0, 5.0)
		)
		_draw_on_cloth(PackedVector2Array([at, at + run]), edge, scuff)


## Draws a line only where it lies on the cloth, so no wear paints past the tab's edge.
func _draw_on_cloth(line: PackedVector2Array, edge: PackedVector2Array, ink: Color) -> void:
	for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, edge):
		draw_polyline(part, ink, 1.0)


## KITTY across the part of the tab that stands above the card, centred by its ink.
func _draw_word(box: Rect2, worn: float) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var said: String = KittyTab.word()
	var across: float = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, _type).x
	var drop: float = WordBox.cap_drop(font, _type)
	var caps: float = font.get_ascent(_type) - drop
	var shown_tall: float = STANDS
	var baseline: float = box.position.y + (shown_tall + caps) / 2.0
	var left: float = box.position.x + (box.size.x - across) / 2.0
	draw_string(
		font,
		Vector2(left, baseline),
		said,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		_type,
		KittyTab.word_colour(worn)
	)
