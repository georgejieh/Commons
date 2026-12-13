class_name HintTick
extends Control
## Pencilled tick drawn above a hinted card's top left corner, so a hint shows by shape as
## well as by edge colour. It ignores mouse input; wobble and smudges grow with the stage.

## Size of the tick, in card pixels.
const SIZE: Vector2 = Vector2(30, 28)
## Offset of the tick from the card's top left corner.
const AT: Vector2 = Vector2(6, -32)
## Pencil colour.
const GRAPHITE: Color = Color("2e2b27")
## Pencil stroke width, in card pixels.
const WIDTH: float = 3.0
## Width of the pale paper edge under the stroke, in card pixels.
const EDGE_WIDTH: float = 6.5
## Seed for the random wobble, so the tick draws the same each time.
const SEED: int = 8821
## Start of the short stroke, as a share of the size.
const SHORT: Vector2 = Vector2(0.08, 0.55)
## Where the two strokes meet, as a share of the size.
const FOOT: Vector2 = Vector2(0.38, 0.92)
## End of the long stroke, as a share of the size.
const LONG: Vector2 = Vector2(0.95, 0.06)
## Pencil passes over the tick at stage 0 and at the last stage.
const PASSES: Vector2i = Vector2i(2, 4)
## Graphite smudges at stage 0 and at the last stage.
const SMUDGES: Vector2i = Vector2i(1, 9)

## Varies the strokes between cards, so several hinted cards do not look identical.
var salt: int = 0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	position = AT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Shows or hides the tick; `card_salt` varies its strokes. Redraws at the current stage.
func show_on(on: bool, card_salt: int = 0) -> void:
	if on and (not visible or salt != card_salt):
		salt = card_salt
		queue_redraw()
	visible = on


func _draw() -> void:
	var wear_level: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 131 * salt
	var shake: float = 0.6 + 2.4 * wear_level
	var stroke: PackedVector2Array = [SHORT * size, FOOT * size, LONG * size]
	draw_polyline(stroke, Color(ScreenKit.PAPER, 0.85), EDGE_WIDTH, true)
	var graphite: Color = BowlGrime.faded(GRAPHITE, wear_level)
	for _pass: int in roundi(lerpf(PASSES.x, PASSES.y, wear_level)):
		var shaken: PackedVector2Array = []
		for point: Vector2 in stroke:
			shaken.append(point + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake)
		draw_polyline(shaken, Color(graphite, rng.randf_range(0.6, 0.95)), WIDTH, true)
	var smudge: Color = Color(graphite, 0.18 + 0.2 * wear_level)
	for _spot: int in roundi(lerpf(SMUDGES.x, SMUDGES.y, wear_level)):
		var along: Vector2 = stroke[1].lerp(stroke[rng.randi_range(0, 2)], rng.randf())
		var off: Vector2 = (
			Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)) * (0.5 + wear_level)
		)
		draw_circle(along + off, rng.randf_range(0.6, 1.6 + wear_level), smudge)
