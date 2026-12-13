class_name ThingMotion
extends RefCounted
## Poses for the desk props' use and touch motions, as a function of a clock from 0 to 1.
## A use plays once and ends at rest; a held motion stays at its end until released, then
## reverses. Toys only turn and squash, and every motion ends where it began.

## The motions. The first group belongs to the controls, the second to the toys.
enum Kind {
	STAMP,
	MUG,
	SPECTACLES,
	BOOKLET,
	TILE,
	DISH,
	KEYS,
	ROCK,
	SQUEEZE,
	RATTLE,
	LEAF,
	RIFFLE,
	TAP,
}

## Duration of each motion in seconds; for a held motion, the time to reach its end.
const TIMES: Dictionary[Kind, float] = {
	Kind.STAMP: 0.22,
	Kind.MUG: 0.35,
	Kind.SPECTACLES: 0.2,
	Kind.BOOKLET: 0.2,
	Kind.TILE: 0.18,
	Kind.DISH: 0.2,
	Kind.KEYS: 0.5,
	Kind.ROCK: 0.4,
	Kind.SQUEEZE: 0.35,
	Kind.RATTLE: 0.3,
	Kind.LEAF: 0.4,
	Kind.RIFFLE: 0.35,
	Kind.TAP: 0.3,
}
## Motions that stay at their end while the thing they answer lasts.
const HELD: Array[Kind] = [Kind.SPECTACLES, Kind.BOOKLET, Kind.DISH]
## Point on the clock where the stamp hits its pad.
const STRIKE: float = 0.3
## Point on the clock where the stamp is highest, before it comes down.
const STAMP_TOP: float = 0.165
## Height the stamp rises before the strike, in pixels.
const STAMP_RISE: float = 40.0
## Backward tilt of the stamp at its highest, in radians.
const STAMP_TILT: float = 0.24
## Distance the strike knocks the stamp's label down, in pixels.
const STAMP_JOLT: float = 4.0
## Height the mug is lifted as it tips, in pixels.
const MUG_LIFT: float = 20.0
## Initial swing of the keys from their hook, in radians (about 24 px at the lowest key's tip).
const KEYS_REACH: float = 0.45
## Point on the clock where the keys swing furthest.
const KEYS_FURTHEST: float = 0.125
## Horizontal widening of the spectacles as they unfold, as a fraction. It is horizontal only
## so they stay centred under their label and no taller than the open picture.
const SPECTACLES_SPREAD: float = 0.06
## Height the booklet shrinks by as its cover lifts, as a fraction, so the turned corner stays
## within the open picture.
const BOOKLET_SETTLE: float = 0.04
## Fraction of the tile's height still shown when it is on edge (10 px of 60).
const TILE_EDGE: float = 0.17


## Returns the pose of `kind` at point `t` of its clock. `strength` scales a toy's answer, as a
## box rattles harder when Denunciation is high.
static func pose(kind: Kind, t: float, strength: float = 1.0) -> ThingPose:
	var clamped_t: float = clampf(t, 0.0, 1.0)
	if clamped_t >= 1.0 and not is_held(kind):
		return ThingPose.new()
	match kind:
		Kind.STAMP:
			return _stamp(clamped_t)
		Kind.MUG:
			return _mug(clamped_t)
		Kind.TILE:
			return _tile(clamped_t)
		Kind.KEYS:
			return _swing(clamped_t, KEYS_REACH, 2.0, Vector2(0.5, 0.0))
		Kind.ROCK:
			return _swing(clamped_t, 0.17, 2.0, Vector2(0.5, 1.0))
		Kind.RATTLE:
			return _swing(clamped_t, 0.035 * strength, 3.0, Vector2(0.5, 1.0))
		Kind.RIFFLE:
			return _swing(clamped_t, 0.05, 3.0, Vector2(0.0, 1.0))
		Kind.TAP:
			return _swing(clamped_t, 0.14, 1.0, Vector2(0.5, 0.5))
		Kind.SQUEEZE:
			return _squeeze(clamped_t, Vector2(0.08, -0.1))
		Kind.LEAF:
			return _squeeze(clamped_t, Vector2(-0.02, 0.05))
	return _held(kind, clamped_t)


## True for a motion that stays at its end while the thing it answers lasts.
static func is_held(kind: Kind) -> bool:
	return kind in HELD


## Lifts and tilts back, strikes the pad, squashes, knocks the label down, throws ink flecks
## and settles.
static func _stamp(t: float) -> ThingPose:
	var result: ThingPose = ThingPose.new()
	if t < STRIKE:
		result.face = ThingPose.Face.OPEN
		var up: float = _ease(t / STAMP_TOP)
		if t >= STAMP_TOP:
			var down: float = (t - STAMP_TOP) / (STRIKE - STAMP_TOP)
			up = 1.0 - down * down
		result.offset.y = -STAMP_RISE * up
		result.turn = -STAMP_TILT * up
		return result
	result.face = ThingPose.Face.REST
	var after: float = (t - STRIKE) / (1.0 - STRIKE)
	var give: float = clampf(1.0 - after / 0.35, 0.0, 1.0)
	result.squash = Vector2(1.0 + 0.12 * give, 1.0 - 0.16 * give)
	result.offset.y = 2.0 * give
	result.jolt = STAMP_JOLT * give
	result.flecks = after if after < 1.0 else -1.0
	return result


## Lifts, tips toward the player as for a sip, and sets down with a settle.
static func _mug(t: float) -> ThingPose:
	var result: ThingPose = ThingPose.new()
	var up: float = minf(t / 0.3, 1.0) if t < 0.7 else maxf(1.0 - (t - 0.7) / 0.2, 0.0)
	result.offset.y = -MUG_LIFT * _ease(up)
	if t >= 0.3 and t < 0.7:
		result.face = ThingPose.Face.OPEN
		result.turn = -0.12 * sin((t - 0.3) / 0.4 * PI)
	if t >= 0.9 and t < 1.0:
		var settle: float = sin((t - 0.9) / 0.1 * PI)
		result.squash = Vector2(1.0 + 0.04 * settle, 1.0 - 0.05 * settle)
	return result


## Flips about the long axis with a small hop, showing the old face until it is on edge.
static func _tile(t: float) -> ThingPose:
	var result: ThingPose = ThingPose.new()
	result.pivot = Vector2(0.5, 0.5)
	# On edge the tile still shows its thickness.
	result.squash.y = maxf(absf(cos(t * PI)), TILE_EDGE)
	result.offset.y = -8.0 * sin(t * PI)
	if t < 0.5:
		result.face = ThingPose.Face.BEFORE
	if t >= 1.0:
		result.squash.y = 1.0
	return result


## Damped swing about `pivot` with `swings` full swings over the clock, ending still.
static func _swing(t: float, reach: float, swings: float, pivot: Vector2) -> ThingPose:
	var result: ThingPose = ThingPose.new()
	result.pivot = pivot
	if t < 1.0:
		result.turn = reach * sin(t * swings * TAU) * (1.0 - t)
	return result


## Scales by `grow` at the middle of the clock and returns to normal.
static func _squeeze(t: float, grow: Vector2) -> ThingPose:
	var result: ThingPose = ThingPose.new()
	if t < 1.0:
		result.squash = Vector2.ONE + grow * sin(t * PI)
	return result


## Pose of a held motion at fraction `t` of the way to its end. The spectacles widen, the
## booklet's cover lifts and the dish moves toward the player. None rises above its open
## picture, so each stays clear of the plate above.
static func _held(kind: Kind, t: float) -> ThingPose:
	var result: ThingPose = ThingPose.new()
	if t <= 0.0:
		return result
	var eased: float = _ease(t)
	match kind:
		Kind.SPECTACLES:
			result.squash = Vector2(1.0 + SPECTACLES_SPREAD * eased, 1.0)
			result.face = ThingPose.Face.OPEN if t > STRIKE else ThingPose.Face.REST
		Kind.BOOKLET:
			result.turn = -0.05 * eased
			result.squash = Vector2(1.0, 1.0 - BOOKLET_SETTLE * eased)
			result.face = ThingPose.Face.OPEN if t > STRIKE else ThingPose.Face.REST
		Kind.DISH:
			result.offset.y = 10.0 * eased
			result.squash = Vector2.ONE * (1.0 + 0.04 * eased)
	return result


static func _ease(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)
