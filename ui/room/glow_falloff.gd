class_name GlowFalloff
extends RefCounted
## How a room's glow (RoomGlow) falls off round its thing: rings of copies of the thing's
## shape, each at most BAND wide, out to the glow's reach, so it shows no tier. The rings
## of StoreRoom.glow_rings were once drawn as three rings of eight copies, and a called glow
## a second time further out; each showed as a tier 5 to 8 px wide with a hard outer step,
## and eight directions left scallops on a curve (the eighth render). The strength each
## tier shows now is theirs at their middles, eased between them and down to nothing at the
## reach, never more than STEP_MOST below the tier inside it; each ring's copies are as
## strong as that asks, given every ring outside it lies over it too. Enough directions
## that a curve at the called reach shows no scallop over SCALLOP_MOST px.

## How many directions round the thing each ring is drawn in.
const DIRECTIONS: int = 10
## How many copies round the thing a ring of StoreRoom.glow_rings gives the strength of.
const RING_DIRECTIONS: int = 8
## The widest a ring is, in pixels.
const BAND: float = 1.0
## The most one tier's strength may fall from the tier inside it: a gradient's fall across
## one pixel, as the eased old rings ask at their steepest.
const STEP_MOST: float = 0.08
## The deepest scallop between two directions at the called reach, in pixels.
const SCALLOP_MOST: float = 1.5


## How far the glow reaches past the thing's shape, in pixels, called or not.
static func reach(called: bool) -> float:
	var room: StoreRoom = RoomKit.ROOM
	return room.glow_reach * (room.glow_call_reach if called else 1.0)


## How wide each ring is, in pixels: the reach shared out in rings of BAND or less.
static func band(called: bool) -> float:
	return reach(called) / ceilf(reach(called) / BAND)


## The strength each tier of the glow shows, nearest first, before its patchiness and its
## breath: a tier is the band between one ring and the next.
static func tiers(called: bool) -> PackedFloat32Array:
	var points: PackedVector2Array = was(called)
	var count: int = ceili(reach(called) / BAND)
	var wide: float = band(called)
	var made: PackedFloat32Array = PackedFloat32Array()
	for tier: int in count:
		var strength: float = _eased(points, (tier + 0.5) * wide)
		if not made.is_empty():
			var inside: float = made[made.size() - 1]
			strength = clampf(strength, inside - STEP_MOST, inside)
		made.append(strength)
	return made


## The strength the glow showed when it was drawn in StoreRoom.glow_rings, as points: the
## middle of each tier it showed and that tier's strength, then its edge at nothing. A tier
## showed every ring that reached past it, each as strong as its ring.
static func was(called: bool) -> PackedVector2Array:
	var room: StoreRoom = RoomKit.ROOM
	var rings: int = room.glow_rings.size()
	var reaches: PackedFloat32Array = PackedFloat32Array()
	var strengths: PackedFloat32Array = PackedFloat32Array()
	for ring: int in rings:
		var out: float = room.glow_reach * (ring + 1.0) / rings
		reaches.append(out)
		strengths.append(room.glow_rings[ring])
		if called:
			reaches.append(out * room.glow_call_reach)
			strengths.append(room.glow_rings[ring])
	var ends: Array[float] = []
	for out: float in reaches:
		if not ends.has(out):
			ends.append(out)
	ends.sort()
	var points: PackedVector2Array = PackedVector2Array()
	var inner: float = 0.0
	for end: float in ends:
		var middle: float = (inner + end) / 2.0
		var through: float = 1.0
		for index: int in reaches.size():
			if reaches[index] >= middle:
				through *= 1.0 - strengths[index]
		points.append(Vector2(middle, 1.0 - through))
		inner = end
	points.append(Vector2(inner, 0.0))
	return points


## How patchy each of count copies is, from 1 for none down to the wear's patchiness:
## the unevenness drawn from seeded, the same each time.
static func patches(seeded: int, count: int) -> PackedFloat32Array:
	var room: StoreRoom = RoomKit.ROOM
	var worn: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	var patchy: float = lerpf(room.glow_patchy.x, room.glow_patchy.y, clampf(worn, 0.0, 1.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seeded
	var made: PackedFloat32Array = PackedFloat32Array()
	for index: int in count:
		made.append(1.0 - patchy * rng.randf())
	return made


## Where the copies of the shape are drawn, nearest ring first: an offset in pixels (x and
## y) and a strength from 0 to 1 (z), uneven as seeded says; DIRECTIONS a ring, for each
## ring whose tier is stronger than the one outside it.
static func copies(seeded: int, called: bool) -> Array[Vector3]:
	var shown: PackedFloat32Array = tiers(called)
	var count: int = shown.size()
	var wide: float = band(called)
	var patch: PackedFloat32Array = patches(seeded, count * DIRECTIONS)
	var made: Array[Vector3] = []
	for ring: int in count:
		var outside: float = shown[ring + 1] if ring + 1 < count else 0.0
		# The ring's own share of its tier, which every ring outside it covers too, spread
		# over its copies as RING_DIRECTIONS copies once stacked.
		var own: float = 1.0 - (1.0 - shown[ring]) / maxf(1.0 - outside, 0.001)
		var each: float = 1.0 - pow(1.0 - own, float(RING_DIRECTIONS) / DIRECTIONS)
		# A tier no stronger than the one outside it needs no copies of its own.
		if each <= 0.0:
			continue
		for direction: int in DIRECTIONS:
			var turn: float = TAU * (direction + 0.5 * (ring % 2)) / DIRECTIONS
			var at: Vector2 = Vector2.from_angle(turn) * wide * (ring + 1.0)
			made.append(Vector3(at.x, at.y, each * patch[ring * DIRECTIONS + direction]))
	return made


## The strength points give at distance, eased straight between them; the first point's
## inside it and nothing past the last.
static func _eased(points: PackedVector2Array, distance: float) -> float:
	if distance <= points[0].x:
		return points[0].y
	for index: int in range(1, points.size()):
		var high: Vector2 = points[index]
		if distance <= high.x:
			var low: Vector2 = points[index - 1]
			return lerpf(low.y, high.y, (distance - low.x) / maxf(high.x - low.x, 0.001))
	return 0.0
