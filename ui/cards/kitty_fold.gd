class_name KittyFold
extends Control
## The mark of a card the player took from the kitty as landlord: the card's top left
## corner turned down over its face, a dog-ear. The corner is folded along a line across it,
## so where it was the paper beneath shows, in the card's shadow, and the flap lies over the
## face with its underside up, a shade darker than the stock, a thin shadow under it and a
## pale crease along the fold. It is the card's own paper and tells by its shape, not by a
## colour, so the grayscale pass reads it. It takes the top left because that is the corner
## a fanned hand and a spread play leave showing; the rank stands below and right of it, and
## every other mark lower down the same edge. Nothing in the village is new (art/STYLE.md):
## at stage 0 the flap is rubbed and tea has spotted it, and each stage darkens the paper,
## spots it more and roughens the fold's edge.

## How far along the card's top and left edges the fold line meets them, in card pixels.
const LEG: float = 14.0
## The radius the card's top left corner is cut at (CardStock), which the flap carries over.
const CORNER: float = CardStock.CORNERS[0]
## Points along the cut corner's curve, each way.
const ARC_STEPS: int = 6
## How far the flap's shadow falls, down and to the right, in card pixels.
const SHADOW: Vector2 = Vector2(1.0, 1.4)
## The box the fold draws in, in card pixels: the flap and its shadow, from the corner.
const SIZE: Vector2 = Vector2(LEG + 2.0, LEG + 2.0)
## How much darker the flap's underside is than the stock, at stage 0 and at the last stage.
const UNDERSIDE: Vector2 = Vector2(0.16, 0.3)
## How much darker the paper beneath shows than the stock, in the card's shadow.
const BENEATH: Vector2 = Vector2(0.34, 0.46)
## Tea spots on the flap at stage 0 and at the last stage.
const SPOTS: Vector2i = Vector2i(1, 5)
## Seeds the fold's random wear, so a card draws the same each time.
const SEED: int = 6143

## Varies the wear from card to card, so three folded cards are not one stamp repeated.
var salt: int = 0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Turns the corner down, or back up, drawn again at the stage the art shows now.
func show_on(on: bool, card_salt: int = 0) -> void:
	visible = on
	salt = card_salt
	if on:
		queue_redraw()


## The corner the fold takes away: from the left edge at the fold line up round the cut
## corner to the top edge at the fold line, in card pixels.
static func corner() -> PackedVector2Array:
	var points: PackedVector2Array = [Vector2(0.0, LEG)]
	for step: int in ARC_STEPS + 1:
		var angle: float = PI + PI / 2.0 * step / ARC_STEPS
		points.append(Vector2(CORNER, CORNER) + Vector2.from_angle(angle) * CORNER)
	points.append(Vector2(LEG, 0.0))
	return points


## The flap lying on the face: the corner reflected across the fold line.
static func flap() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for point: Vector2 in corner():
		points.append(Vector2(LEG - point.y, LEG - point.x))
	return points


## The box the flap and its shadow cover, in card pixels, for the layout tests.
static func reach() -> Rect2:
	var box: Rect2 = Rect2(Vector2.ZERO, Vector2.ZERO)
	for point: Vector2 in flap():
		box = box.expand(point + SHADOW)
	return box


func _draw() -> void:
	var worn: float = BowlGrime.wear()
	var stock: Color = BowlGrime.aged(ScreenKit.CARD_STOCK, worn)
	draw_colored_polygon(corner(), stock.darkened(lerpf(BENEATH.x, BENEATH.y, worn)))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + salt
	var lying: PackedVector2Array = _frayed(flap(), rng, worn)
	var shadow: PackedVector2Array = []
	for point: Vector2 in lying:
		shadow.append(point + SHADOW)
	draw_colored_polygon(shadow, Color(ScreenKit.INK, 0.3 + 0.15 * worn))
	draw_colored_polygon(lying, stock.darkened(lerpf(UNDERSIDE.x, UNDERSIDE.y, worn)))
	draw_polyline(lying, Color(ScreenKit.INK, 0.35 + 0.2 * worn), 1.0, true)
	var crease: Color = Color(stock.lightened(0.25), 0.85 - 0.3 * worn)
	draw_line(Vector2(LEG, 0.0), Vector2(0.0, LEG), crease, 1.0, true)
	for _spot: int in roundi(lerpf(SPOTS.x, SPOTS.y, worn)):
		var at: Vector2 = Vector2(rng.randf_range(4.0, LEG - 3.0), rng.randf_range(4.0, LEG - 3.0))
		if at.x + at.y > LEG + 1.0:
			draw_circle(at, rng.randf_range(0.4, 0.8 + 0.4 * worn), Color(BowlGrime.TEA, 0.45))


## The flap's outer edge roughened by wear, its two ends on the fold line kept where they are.
static func _frayed(
	points: PackedVector2Array, rng: RandomNumberGenerator, worn: float
) -> PackedVector2Array:
	var rough: PackedVector2Array = points.duplicate()
	for index: int in range(1, rough.size() - 1):
		var nudge: float = rng.randf_range(-0.3, 0.3) * (0.4 + worn)
		rough[index] += Vector2(nudge, -nudge)
	return rough
