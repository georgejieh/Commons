class_name BowlGrime
extends RefCounted
## Wear on the dice bowl and its dice. Even at corruption stage 0 the glaze is yellowed,
## crazed and tea-stained; each stage adds cracks, chips and dirt until the red 1 becomes an
## eye. Drawn from fixed seeds, so the same bowl appears every time.

## Wear at corruption stage 0.
const BASE_WEAR: float = 0.3
## The corruption stage from which the red 1 becomes an eye.
const EYE_STAGE: int = 7
## Yellowed bone tone that clean colours are pulled toward as they age.
const BONE: Color = Color("dcc79a")
## Clay colour showing where a chip has bitten through the glaze.
const CLAY: Color = Color("7d6248")
## Dark brown of crazing lines, dirt and scratches.
const CRACK: Color = Color("3a2c1e")
## Tea brown of stains in the well and grime along a die's edges.
const TEA: Color = Color("5a3d1e")
## Dried-blood red of the ring in the worst stages and of the eye's iris.
const DRIED: Color = Color("47120f")
## Seed the bowl and dice wear is drawn from.
const SEED: int = 5417
## Number of craze lines on the bowl: x at no wear, y at full wear.
const CRACKS: Vector2i = Vector2i(9, 34)
## Number of dirt specks on the bowl: x at no wear, y at full wear.
const SPECKS: Vector2i = Vector2i(40, 170)
## Number of chips out of the bowl's rim: x at no wear, y at full wear.
const CHIPS: Vector2i = Vector2i(2, 7)
## Number of tea blotches on the bowl: x at no wear, y at full wear.
const BLOTCHES: Vector2i = Vector2i(4, 11)
## Number of scratches on each die's face: x at no wear, y at full wear.
const SCRATCHES: Vector2i = Vector2i(2, 7)


## Current wear, from BASE_WEAR at stage 0 to 1 at the last stage, for the art stage (capped
## by the horror-intensity setting).
static func wear() -> float:
	var last: float = maxf(BoardState.CORRUPTION_STAGES - 1.0, 1.0)
	return lerpf(BASE_WEAR, 1.0, clampf(ArtStages.art_stage() / last, 0.0, 1.0))


## True once the stage is deep enough for the red 1 to become an eye.
static func watching() -> bool:
	return ArtStages.art_stage() >= EYE_STAGE


## Returns `clean` aged by handling: pulled toward bone and darkened, more with `wear_level`.
static func aged(clean: Color, wear_level: float) -> Color:
	return clean.lerp(BONE, 0.42 + 0.3 * wear_level).darkened(0.02 + 0.2 * wear_level)


## Returns ink or print `clean` faded toward the paper by `wear_level`, never so far that
## text stops being legible.
static func faded(clean: Color, wear_level: float) -> Color:
	return clean.lerp(BONE, 0.12 * wear_level)


## Draws the bowl's grime on `canvas`, centred on `center`: tea stains in the well, crazing,
## dirt, chips in the rim down to the clay and, at the worst stages, a dried ring.
static func bowl(
	canvas: CanvasItem, center: Vector2, radius: float, alpha: float, wear_level: float
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var stain: Color = Color(TEA, alpha * (0.07 + 0.2 * wear_level))
	canvas.draw_arc(center, radius * 0.47, 0.0, TAU, 72, stain, radius * 0.07, true)
	for _blotch: int in _count(BLOTCHES, wear_level):
		var spot: Vector2 = center + _in_disc(rng, radius * 0.8)
		var reach: float = radius * rng.randf_range(0.04, 0.12)
		# Two offset washes give the stain a soft, uneven edge.
		canvas.draw_circle(spot, reach, Color(stain, stain.a * 0.6))
		canvas.draw_circle(
			spot + _in_disc(rng, reach * 0.6), reach * 0.7, Color(stain, stain.a * 0.6)
		)
	var hair: Color = Color(CRACK, alpha * (0.22 + 0.45 * wear_level))
	for _crack: int in _count(CRACKS, wear_level):
		canvas.draw_polyline(_crack_line(rng, center, radius), hair, 1.0 + wear_level, true)
	var dirt: Color = Color(CRACK, alpha * (0.3 + 0.4 * wear_level))
	for _speck: int in _count(SPECKS, wear_level):
		canvas.draw_circle(center + _in_disc(rng, radius * 0.97), rng.randf_range(0.8, 2.6), dirt)
	for _chip: int in _count(CHIPS, wear_level):
		# A chip bites into the rim from inside its edge, down to the clay.
		var bite: float = radius * rng.randf_range(0.015, 0.035)
		var edge: Vector2 = center + Vector2.from_angle(rng.randf() * TAU) * (radius - bite * 0.7)
		canvas.draw_circle(edge, bite, Color(CLAY, alpha))
	var dried: float = clampf((wear_level - 0.6) / 0.4, 0.0, 1.0)
	if dried > 0.0:
		var ring: Color = Color(DRIED, alpha * 0.5 * dried)
		canvas.draw_arc(center, radius * 0.3, 0.3, TAU * 0.86, 48, ring, radius * 0.09, true)


## Draws a die's wear in the die's own space (centre at the origin): scratches, edge grime
## and a knocked corner. `die_index` gives each die its own wear.
static func die(
	canvas: CanvasItem, side: float, alpha: float, wear_level: float, die_index: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 97 * (die_index + 1)
	var half: float = side / 2.0
	var mark: Color = Color(CRACK, alpha * (0.2 + 0.35 * wear_level))
	for _scratch: int in _count(SCRATCHES, wear_level):
		var from: Vector2 = (
			Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half)) * 0.8
		)
		var reach: Vector2 = (
			Vector2.from_angle(rng.randf() * TAU) * side * rng.randf_range(0.15, 0.4)
		)
		var to: Vector2 = (from + reach).clamp(
			Vector2.ONE * -half * 0.85, Vector2.ONE * half * 0.85
		)
		canvas.draw_line(from, to, mark, 1.0, true)
	var edge: Color = Color(TEA, alpha * (0.12 + 0.3 * wear_level))
	var inset: float = half * 0.86
	canvas.draw_rect(Rect2(-inset, -inset, inset * 2.0, inset * 2.0), edge, false, 3.0)
	var corner: Vector2 = Vector2(1 if die_index % 2 == 0 else -1, 1) * half * 0.84
	canvas.draw_circle(corner, side * (0.05 + 0.07 * wear_level), Color(CLAY, alpha * 0.85))


## Draws the red 1 as an eye over the pip: a dark iris ring, a pupil and a glint.
static func eye(canvas: CanvasItem, radius: float, alpha: float) -> void:
	canvas.draw_arc(Vector2.ZERO, radius * 0.72, 0.0, TAU, 32, Color(DRIED, alpha), 2.0, true)
	canvas.draw_circle(Vector2.ZERO, radius * 0.42, Color(0.04, 0.03, 0.03, alpha))
	canvas.draw_circle(Vector2(-0.2, -0.22) * radius, radius * 0.12, Color(1, 1, 1, alpha * 0.8))


static func _count(span: Vector2i, wear_level: float) -> int:
	return roundi(lerpf(span.x, span.y, wear_level))


static func _in_disc(rng: RandomNumberGenerator, radius: float) -> Vector2:
	return Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf())


## Builds one craze line: a few short bent strokes running outward from a point in the glaze.
static func _crack_line(
	rng: RandomNumberGenerator, center: Vector2, radius: float
) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	var point: Vector2 = center + _in_disc(rng, radius * 0.75)
	var heading: float = rng.randf() * TAU
	line.append(point)
	for _bend: int in rng.randi_range(2, 4):
		heading += rng.randf_range(-0.7, 0.7)
		point += Vector2.from_angle(heading) * radius * rng.randf_range(0.06, 0.16)
		if point.distance_to(center) > radius * 0.98:
			break
		line.append(point)
	return line
