class_name KittySlip
extends Control
## The mark of a card the player took from the kitty as landlord: a slip of the landlord's
## ledger paper tucked behind the card, standing up past its top edge at the left, where no
## card of a fanned hand covers anything. It is the Work Points ledger's stock with its red
## margin rule and a faint ruled line, its top torn on the skew, held off the poster behind
## the hand and off a neighbour's cream by a dark keyline and a short shadow, so the three
## of a landlord's hand are the only things standing above the hand's top line and are
## found at a glance, in grayscale too. No vermilion fill and no gold: those are signals of
## their own. Drawn behind the card's face as its child, it turns with the card in the fan,
## rises with it when the card is picked and lands with it on the pile. Nothing in the
## village is new (art/STYLE.md): at stage 0 the slip is yellowed and tea has spotted it,
## and each stage browns it, spots it more and tears its top deeper.

## How far in from the card's left edge the slip's left edge stands, in card pixels.
const LEFT: float = 5.0
## How wide the slip is, in card pixels.
const WIDE: float = 20.0
## How far the slip's torn top stands clear above the card's top edge at its left end (x)
## and its right end (y), in card pixels: cut on the skew.
const STANDS: Vector2 = Vector2(14.0, 12.0)
## How far down behind the card the slip runs, in card pixels; the card's face hides it.
const TUCKED: float = 14.0
## How far the slip's shadow falls, down and to the right, in card pixels.
const SHADOW: Vector2 = Vector2(1.5, 1.5)
## The width of the dark keyline round the slip, in card pixels.
const KEYLINE: float = 1.5
## How far the red margin rule stands in from the slip's left edge, in card pixels.
const MARGIN: float = 5.0
## How far under the torn top the faint ruled line runs, in card pixels.
const RULED: float = 6.0
## How deep the torn top's teeth bite at stage 0 (x) and at the last stage (y), in pixels.
const TEAR: Vector2 = Vector2(0.8, 2.0)
## The teeth along the torn top.
const TEETH: int = 5
## Tea spots on the slip at stage 0 and at the last stage.
const SPOTS: Vector2i = Vector2i(1, 4)
## The keyline's ink, a little faded by the stage, never so far it stops holding the edge.
const KEYLINE_ALPHA: float = 0.9
## The shadow's ink.
const SHADOW_ALPHA: float = 0.4
## Seeds the slip's random wear, so a card draws the same each time.
const SEED: int = 6151

## Varies the wear from card to card, so three slips are not one stamp repeated.
var salt: int = 0


func _init() -> void:
	var box: Rect2 = reach()
	position = box.position
	size = box.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Tucks the slip behind the card, or takes it out, drawn again at the stage the art shows
## now.
func show_on(on: bool, card_salt: int = 0) -> void:
	visible = on
	salt = card_salt
	if on:
		queue_redraw()


## The slip's paper, untorn, in card pixels: its skewed top above the card's top edge, its
## foot tucked behind the card.
static func outline() -> PackedVector2Array:
	return PackedVector2Array(
		[
			Vector2(LEFT, -STANDS.x),
			Vector2(LEFT + WIDE, -STANDS.y),
			Vector2(LEFT + WIDE, TUCKED),
			Vector2(LEFT, TUCKED),
		]
	)


## The box the slip, its keyline and its shadow cover, in card pixels, for the layout tests.
static func reach() -> Rect2:
	var box: Rect2 = Rect2(outline()[0], Vector2.ZERO)
	for point: Vector2 in outline():
		box = box.expand(point).expand(point + SHADOW)
	return box.grow(KEYLINE / 2.0 + TEAR.y)


## The part of the slip that shows, standing above the card's top edge, with its keyline
## and shadow, in card pixels, for the layout tests.
static func shown() -> Rect2:
	var box: Rect2 = reach()
	return Rect2(box.position, Vector2(box.size.x, -box.position.y))


func _draw() -> void:
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + salt
	var paper: PackedVector2Array = []
	for point: Vector2 in _torn(rng, worn):
		paper.append(point - position)
	var shadow: PackedVector2Array = []
	for point: Vector2 in paper:
		shadow.append(point + SHADOW)
	draw_colored_polygon(shadow, Color(ScreenKit.INK, SHADOW_ALPHA))
	var stock: Color = BowlGrime.aged(ScreenKit.PAPER, worn)
	draw_colored_polygon(paper, stock)
	var top: float = -STANDS.x - position.y
	var left: float = LEFT - position.x
	var desk: DeskTop = TableDesk.DESK
	var ruled: Vector2 = Vector2(left, top + RULED)
	LedgerRules.ink(self, ruled, ruled + Vector2(WIDE, 0.0), desk.ledger_rule_ink, 1.0, salt)
	var margin: Vector2 = Vector2(left + MARGIN, top + 2.0)
	var red: Color = Color(desk.ledger_margin_ink, 0.8)
	LedgerRules.ink(self, margin, Vector2(margin.x, TUCKED - position.y), red, 1.0, salt + 1)
	for _spot: int in roundi(lerpf(SPOTS.x, SPOTS.y, worn)):
		var at: Vector2 = Vector2(
			left + rng.randf_range(2.0, WIDE - 2.0), top + rng.randf_range(3.0, STANDS.y)
		)
		draw_circle(at, rng.randf_range(0.5, 0.9 + 0.5 * worn), Color(BowlGrime.TEA, 0.4))
	var edge: PackedVector2Array = paper.duplicate()
	edge.append(paper[0])
	var keyline: Color = BowlGrime.faded(ScreenKit.INK, worn)
	draw_polyline(edge, Color(keyline, KEYLINE_ALPHA), KEYLINE, true)


## The slip's outline in card pixels with its top torn: teeth along the skewed top that bite
## deeper as the stage wears the paper, its sides and foot kept straight.
static func _torn(rng: RandomNumberGenerator, worn: float) -> PackedVector2Array:
	var corners: PackedVector2Array = outline()
	var made: PackedVector2Array = [corners[0]]
	var bite: float = lerpf(TEAR.x, TEAR.y, worn)
	for tooth: int in range(1, TEETH * 2):
		var along: Vector2 = corners[0].lerp(corners[1], float(tooth) / (TEETH * 2))
		var deep: float = bite * rng.randf_range(0.4, 1.0) if tooth % 2 == 1 else 0.0
		made.append(along + Vector2(rng.randf_range(-0.4, 0.4), deep))
	made.append_array([corners[1], corners[2], corners[3]])
	return made
