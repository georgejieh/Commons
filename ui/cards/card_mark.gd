class_name CardMark
extends Control
## Small mark drawn on a card's left edge for a stamp or an enhancement. Each kind has its own
## shape (seal chop, rosette, wheat ear, pennant, ration coupon) and a dark outline, and is
## drawn in code with wear that grows with the corruption stage.

## Which mark is drawn: a stamp's chop, or the mark of one enhancement.
enum Kind { STAMP, MODEL, SHEAF, PENNANT, SURPLUS }

## Size of each mark, in card pixels.
const SIZE: Vector2 = Vector2(30, 32)
## Dark gold used for the rosette's alternate petals and the wheat.
const GOLD_DARK: Color = Color("8a5a12")
## Tilt of the chop, in radians.
const CHOP_TILT: float = -0.12
## Tilt of the coupon, in radians; opposite to the chop so the two differ.
const COUPON_TILT: float = 0.2
## Petals round the rosette.
const PETALS: int = 8
## Grains on the wheat ear, alternating sides up the stalk.
const KERNELS: int = 6
## Teeth along each torn end of the coupon.
const PERFORATIONS: int = 4
## Seed for the marks' random wear, so a mark draws the same each time.
const SEED: int = 3307
## Number of ink gaps on the chop (and spots on the coupon) at stage 0 and at the last stage.
const GAPS: Vector2i = Vector2i(2, 7)
## Mark kind of each enhancement id.
const KINDS: Dictionary[String, Kind] = {
	CardInstance.MODEL: Kind.MODEL,
	CardInstance.SHEAF: Kind.SHEAF,
	CardInstance.PENNANT: Kind.PENNANT,
	CardInstance.SURPLUS: Kind.SURPLUS,
}

## Which mark is drawn.
var kind: Kind = Kind.STAMP


func _init(mark_kind: Kind) -> void:
	kind = mark_kind
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## True when the enhancement has a drawn mark.
static func draws(enhancement_id: String) -> bool:
	return KINDS.has(enhancement_id)


func _draw() -> void:
	match kind:
		Kind.STAMP:
			_draw_chop()
		Kind.MODEL:
			_draw_rosette()
		Kind.SHEAF:
			_draw_sheaf()
		Kind.PENNANT:
			_draw_pennant()
		Kind.SURPLUS:
			_draw_coupon()


## Red square seal with a paper border, three strokes and a stem, tilted and gapped by wear.
func _draw_chop() -> void:
	var wear_level: float = BowlGrime.wear()
	var red: Color = BowlGrime.faded(ScreenKit.RED, wear_level)
	var paper: Color = BowlGrime.aged(ScreenKit.CARD_STOCK, wear_level)
	var side: float = minf(size.x, size.y) - 4.0
	draw_set_transform(size / 2.0, CHOP_TILT)
	var square: Rect2 = Rect2(Vector2.ONE * -side / 2.0, Vector2.ONE * side)
	draw_rect(square.grow(1.5), Color(ScreenKit.INK, 0.85))
	draw_rect(square, red)
	draw_rect(square.grow(-3.0), paper, false, 1.5)
	var inner: float = side / 2.0 - 7.0
	for row: int in 3:
		var y: float = lerpf(-inner, inner, row / 2.0)
		draw_line(Vector2(-inner, y), Vector2(inner, y), paper, 2.0)
	draw_line(Vector2(0.0, -inner), Vector2(0.0, inner), paper, 2.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	for _gap: int in roundi(lerpf(GAPS.x, GAPS.y, wear_level)):
		var at: Vector2 = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * side * 0.45
		draw_circle(at, rng.randf_range(0.6, 1.1 + wear_level * 0.6), Color(paper, 0.7))
	draw_set_transform(Vector2.ZERO, 0.0)


## Petals round a gold boss, with two ribbon tails below.
func _draw_rosette() -> void:
	var wear_level: float = BowlGrime.wear()
	var radius: float = size.x / 2.0 - 3.0
	var center: Vector2 = Vector2(size.x / 2.0, radius + 2.0)
	for side: float in [-1.0, 1.0]:
		var tail: PackedVector2Array = [
			center + Vector2(side * 2.0, 0.0),
			center + Vector2(side * 8.0, size.y - center.y),
			center + Vector2(side * 3.0, size.y - center.y - 3.0),
		]
		draw_colored_polygon(tail, BowlGrime.faded(ScreenKit.RED, wear_level))
	var gold: Color = BowlGrime.faded(ScreenKit.GOLD, wear_level)
	var dark: Color = BowlGrime.faded(GOLD_DARK, wear_level)
	var red: Color = BowlGrime.faded(ScreenKit.RED, wear_level)
	# A dark edge round the whole rosette, so it reads over stock and art alike.
	draw_circle(center, radius * 1.08, Color(ScreenKit.INK, 0.8))
	for petal: int in PETALS:
		var at: Vector2 = center + Vector2.from_angle(TAU * petal / PETALS) * radius * 0.62
		draw_circle(at, radius * 0.42, red if petal % 2 == 0 else dark)
		draw_circle(at, radius * 0.32, gold)
	draw_circle(center, radius * 0.5, red)
	draw_circle(center, radius * 0.36, gold)
	draw_circle(center, radius * 0.16, red)
	# Tarnish creeps round the boss from one side.
	var tarnish: Color = Color(BowlGrime.TEA, 0.25 + 0.45 * wear_level)
	draw_arc(
		center, radius * 0.44, 0.6, 0.6 + PI * (0.4 + 0.8 * wear_level), 16, tarnish, 1.5, true
	)


## Wheat ear on a leaning stalk with grains, two awns and a red band.
func _draw_sheaf() -> void:
	var wear_level: float = BowlGrime.wear()
	var ochre: Color = BowlGrime.faded(GOLD_DARK, wear_level)
	var gold: Color = BowlGrime.aged(ScreenKit.GOLD, wear_level * 0.6)
	var edge: Color = Color(ScreenKit.INK, 0.8)
	var foot: Vector2 = Vector2(size.x * 0.42, size.y - 2.0)
	var tip: Vector2 = Vector2(size.x * 0.6, 3.0)
	draw_line(foot, tip, edge, 4.0, true)
	draw_line(foot, tip, ochre, 2.0, true)
	var along: Vector2 = (tip - foot).normalized()
	var across: Vector2 = along.orthogonal()
	for kernel: int in KERNELS:
		var at: Vector2 = foot.lerp(tip, 0.32 + 0.6 * kernel / float(KERNELS))
		var side: float = -1.0 if kernel % 2 == 0 else 1.0
		draw_colored_polygon(_kernel(at + across * side * 3.2, along, side, 1.0), edge)
		draw_colored_polygon(_kernel(at + across * side * 3.0, along, side, 0.72), gold)
	for side: float in [-1.0, 1.0]:
		draw_line(tip, tip + (along + across * side * 0.5) * 5.0, ochre, 1.2, true)
	var band: Vector2 = foot.lerp(tip, 0.2)
	draw_line(band - across * 5.0, band + across * 5.0, edge, 4.5)
	draw_line(
		band - across * 4.0, band + across * 4.0, BowlGrime.faded(ScreenKit.RED, wear_level), 2.5
	)
	draw_circle(
		band + across * (1.0 - 2.0 * wear_level), 0.6 + wear_level, Color(BowlGrime.TEA, 0.5)
	)


## A lozenge-shaped grain leaning out from the stalk, scaled by `share`.
static func _kernel(at: Vector2, along: Vector2, side: float, share: float) -> PackedVector2Array:
	var lean: Vector2 = (along + along.orthogonal() * side * 0.6).normalized()
	var width: Vector2 = lean.orthogonal() * 2.4 * share
	return PackedVector2Array(
		[at - lean * 3.0 * share, at + width, at + lean * 4.0 * share, at - width]
	)


## Red pennant on a dark staff, with a paper stripe and a notch in the fly that deepens with wear.
func _draw_pennant() -> void:
	var wear_level: float = BowlGrime.wear()
	var staff_x: float = 6.0
	draw_line(
		Vector2(staff_x, 2.0), Vector2(staff_x, size.y - 1.0), Color(ScreenKit.INK, 0.85), 3.0
	)
	draw_circle(Vector2(staff_x, 2.5), 2.0, BowlGrime.aged(ScreenKit.GOLD, wear_level))
	var hoist_top: Vector2 = Vector2(staff_x + 1.0, 4.0)
	var hoist_foot: Vector2 = Vector2(staff_x + 1.0, 20.0)
	var fly: Vector2 = Vector2(size.x - 1.0, 12.0)
	var cut: Vector2 = fly.lerp(Vector2(staff_x + 1.0, 12.0), 0.12 + 0.16 * wear_level)
	var flag: PackedVector2Array = [
		hoist_top, fly + Vector2(0.0, -2.0), cut, fly + Vector2(0.0, 2.0), hoist_foot
	]
	draw_colored_polygon(flag, BowlGrime.faded(ScreenKit.RED, wear_level))
	var outline: PackedVector2Array = flag.duplicate()
	outline.append(hoist_top)
	draw_polyline(outline, Color(ScreenKit.INK, 0.8), 1.5, true)
	var paper: Color = BowlGrime.aged(ScreenKit.CARD_STOCK, wear_level)
	draw_line(hoist_top + Vector2(3.0, 2.0), hoist_foot + Vector2(3.0, -2.0), paper, 2.0)


## Tilted green ration coupon with a paper border, two lines, torn ends and wear spots.
func _draw_coupon() -> void:
	var wear_level: float = BowlGrime.wear()
	var paper: Color = BowlGrime.aged(ScreenKit.CARD_STOCK, wear_level)
	var half: Vector2 = Vector2(size.x / 2.0 - 2.0, 7.5)
	draw_set_transform(size / 2.0, COUPON_TILT)
	draw_colored_polygon(_torn_slip(half + Vector2(1.5, 1.5)), Color(ScreenKit.INK, 0.85))
	draw_colored_polygon(_torn_slip(half), BowlGrime.faded(ScreenKit.COUPON, wear_level))
	var border: Vector2 = half - Vector2(4.0, 2.5)
	draw_rect(Rect2(-border, border * 2.0), paper, false, 1.2)
	for row: float in [-1.5, 2.0]:
		draw_line(Vector2(-half.x + 7.0, row), Vector2(half.x - 7.0, row), paper, 1.3)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 1
	for _spot: int in roundi(lerpf(GAPS.x, GAPS.y, wear_level)):
		var at: Vector2 = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * half * 0.85
		draw_circle(at, rng.randf_range(0.5, 1.0 + wear_level * 0.5), Color(BowlGrime.TEA, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0)


## Outline of the coupon around its centre: straight long sides and toothed short ends.
static func _torn_slip(half: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = [Vector2(-half.x, -half.y), Vector2(half.x, -half.y)]
	var teeth: int = PERFORATIONS * 2
	for tooth: int in range(1, teeth):
		var bite: float = 1.8 if tooth % 2 == 1 else 0.0
		points.append(Vector2(half.x - bite, lerpf(-half.y, half.y, tooth / float(teeth))))
	points.append(Vector2(half.x, half.y))
	points.append(Vector2(-half.x, half.y))
	for tooth: int in range(teeth - 1, 0, -1):
		var bite: float = 1.8 if tooth % 2 == 1 else 0.0
		points.append(Vector2(-half.x + bite, lerpf(-half.y, half.y, tooth / float(teeth))))
	return points
