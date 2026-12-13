class_name GlowFalloff
extends RefCounted
## Computes the smooth falloff of a room glow (RoomGlow): thin rings of offset copies of
## the prop's shape out to the glow's reach, with strengths eased so no tier shows.

## Number of copies drawn around the prop in each ring.
const DIRECTIONS: int = 10
## Number of copies per ring that the strengths in StoreRoom.glow_rings were defined for.
const RING_DIRECTIONS: int = 8
## Maximum ring width, in pixels.
const BAND: float = 1.0
## Largest drop in strength from one tier to the next inside it, matching the steepest
## fall of the eased glow_rings.
const STEP_MOST: float = 0.08
## Largest gap between two directions at the called reach, in pixels, so curves show no
## scallops.
const SCALLOP_MOST: float = 1.5


## How far the glow reaches past the prop's shape, in pixels; further when `called`.
static func reach(called: bool) -> float:
	var room: StoreRoom = RoomKit.ROOM
	return room.glow_reach * (room.glow_call_reach if called else 1.0)


## Width of each ring, in pixels: the reach divided into rings of at most BAND.
static func band(called: bool) -> float:
	return reach(called) / ceilf(reach(called) / BAND)


## Strength of each tier (the band between one ring and the next), nearest first, before
## patchiness and breathing.
static func tiers(called: bool) -> PackedFloat32Array:
	var points: PackedVector2Array = was(called)
	var count: int = ceili(reach(called) / BAND)
	var band_width: float = band(called)
	var result: PackedFloat32Array = PackedFloat32Array()
	for tier: int in count:
		var strength: float = _eased(points, (tier + 0.5) * band_width)
		if not result.is_empty():
			var inside: float = result[result.size() - 1]
			strength = clampf(strength, inside - STEP_MOST, inside)
		result.append(strength)
	return result


## Strength of the glow drawn directly from StoreRoom.glow_rings, as points of (tier middle,
## strength) ending at (reach, 0). A tier combines every ring that reaches past it.
static func was(called: bool) -> PackedVector2Array:
	var room: StoreRoom = RoomKit.ROOM
	var rings: int = room.glow_rings.size()
	var reaches: PackedFloat32Array = PackedFloat32Array()
	var strengths: PackedFloat32Array = PackedFloat32Array()
	for ring: int in rings:
		var reach_out: float = room.glow_reach * (ring + 1.0) / rings
		reaches.append(reach_out)
		strengths.append(room.glow_rings[ring])
		if called:
			reaches.append(reach_out * room.glow_call_reach)
			strengths.append(room.glow_rings[ring])
	var ring_ends: Array[float] = []
	for reach_out: float in reaches:
		if not ring_ends.has(reach_out):
			ring_ends.append(reach_out)
	ring_ends.sort()
	var points: PackedVector2Array = PackedVector2Array()
	var inner: float = 0.0
	for ring_end: float in ring_ends:
		var middle: float = (inner + ring_end) / 2.0
		var remaining: float = 1.0
		for index: int in reaches.size():
			if reaches[index] >= middle:
				remaining *= 1.0 - strengths[index]
		points.append(Vector2(middle, 1.0 - remaining))
		inner = ring_end
	points.append(Vector2(inner, 0.0))
	return points


## Brightness factor of each of `count` copies, from 1 (even) down to the wear's patchiness,
## drawn from `seed_value` so it is the same each time.
static func patches(seed_value: int, count: int) -> PackedFloat32Array:
	var room: StoreRoom = RoomKit.ROOM
	var wear_level: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	var patchiness: float = lerpf(
		room.glow_patchy.x, room.glow_patchy.y, clampf(wear_level, 0.0, 1.0)
	)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var result: PackedFloat32Array = PackedFloat32Array()
	for index: int in count:
		result.append(1.0 - patchiness * rng.randf())
	return result


## Copies of the shape to draw, nearest ring first, as an offset in pixels (x, y) and a
## strength from 0 to 1 (z), made uneven by `seed_value`. Rings whose tier is no stronger
## than the one outside get no copies.
static func copies(seed_value: int, called: bool) -> Array[Vector3]:
	var tier_strengths: PackedFloat32Array = tiers(called)
	var count: int = tier_strengths.size()
	var band_width: float = band(called)
	var patch: PackedFloat32Array = patches(seed_value, count * DIRECTIONS)
	var result: Array[Vector3] = []
	for ring: int in count:
		var outside: float = tier_strengths[ring + 1] if ring + 1 < count else 0.0
		# The ring's own share of its tier (rings outside it overlap it too), spread over its
		# copies as RING_DIRECTIONS copies would stack.
		var own: float = 1.0 - (1.0 - tier_strengths[ring]) / maxf(1.0 - outside, 0.001)
		var copy_strength: float = 1.0 - pow(1.0 - own, float(RING_DIRECTIONS) / DIRECTIONS)
		# A tier no stronger than the one outside it needs no copies.
		if copy_strength <= 0.0:
			continue
		for direction: int in DIRECTIONS:
			var turn: float = TAU * (direction + 0.5 * (ring % 2)) / DIRECTIONS
			var at: Vector2 = Vector2.from_angle(turn) * band_width * (ring + 1.0)
			result.append(Vector3(at.x, at.y, copy_strength * patch[ring * DIRECTIONS + direction]))
	return result


## Strength at `distance`, interpolated linearly between `points`: the first point's
## strength inside it and zero past the last.
static func _eased(points: PackedVector2Array, distance: float) -> float:
	if distance <= points[0].x:
		return points[0].y
	for index: int in range(1, points.size()):
		var high: Vector2 = points[index]
		if distance <= high.x:
			var low: Vector2 = points[index - 1]
			return lerpf(low.y, high.y, (distance - low.x) / maxf(high.x - low.x, 0.001))
	return 0.0
