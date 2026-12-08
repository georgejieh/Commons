class_name ThingMotion
extends RefCounted
## How each thing on the desk moves when it is used or touched (ADR 0046's amendment of
## 2026-12-05), as a pose for each point of its clock, from 0 to 1. A use plays once and
## ends at rest; a held motion goes to its end and stays until it is let go, then comes
## back the same way. A toy only turns and squashes, so a container that lays it out never
## fights the motion, and every motion ends exactly where it began.

## The motions. The first group are the controls', the second the toys'.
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

## How long each motion takes, in seconds: a held one, to its end.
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
## The motions that are held while what they answer stands.
const HELD: Array[Kind] = [Kind.SPECTACLES, Kind.BOOKLET, Kind.DISH]
## Where the stamp strikes its pad, as a share of its clock.
const STRIKE: float = 0.3
## Where the stamp stands highest before it comes down, as a share of its clock.
const STAMP_TOP: float = 0.165
## How high the stamp rises before it strikes, in pixels.
const STAMP_RISE: float = 40.0
## How far the stamp tilts back as it rises, in radians.
const STAMP_TILT: float = 0.24
## How far the stamp's strike knocks its label down, in pixels.
const STAMP_JOLT: float = 4.0
## How high the mug is lifted as it tips, in pixels.
const MUG_LIFT: float = 20.0
## How far the keys first swing from their hook, in radians: the lowest key's tip goes
## about 24 px aside.
const KEYS_REACH: float = 0.45
## Where on their clock the keys reach furthest.
const KEYS_FURTHEST: float = 0.125
## How much wider the spectacles stand as they unfold, as a share: across only, so they
## stay centred over their label and rise no higher than their open picture, clear of
## the plate above.
const SPECTACLES_SPREAD: float = 0.06
## How much the booklet settles as its cover lifts, as a share of its height: its turned
## corner rises no higher than its open picture.
const BOOKLET_SETTLE: float = 0.04
## The share of its height the tile still shows on edge, its thickness: 10 px of 60.
const TILE_EDGE: float = 0.17


## The pose at share t of the motion's clock. strength scales a toy's answer, as a box
## rattles harder once Denunciation is high.
static func pose(kind: Kind, t: float, strength: float = 1.0) -> ThingPose:
	var at: float = clampf(t, 0.0, 1.0)
	if at >= 1.0 and not is_held(kind):
		return ThingPose.new()
	match kind:
		Kind.STAMP:
			return _stamp(at)
		Kind.MUG:
			return _mug(at)
		Kind.TILE:
			return _tile(at)
		Kind.KEYS:
			return _swing(at, KEYS_REACH, 2.0, Vector2(0.5, 0.0))
		Kind.ROCK:
			return _swing(at, 0.17, 2.0, Vector2(0.5, 1.0))
		Kind.RATTLE:
			return _swing(at, 0.035 * strength, 3.0, Vector2(0.5, 1.0))
		Kind.RIFFLE:
			return _swing(at, 0.05, 3.0, Vector2(0.0, 1.0))
		Kind.TAP:
			return _swing(at, 0.14, 1.0, Vector2(0.5, 0.5))
		Kind.SQUEEZE:
			return _squeeze(at, Vector2(0.08, -0.1))
		Kind.LEAF:
			return _squeeze(at, Vector2(-0.02, 0.05))
	return _held(kind, at)


## True for a motion held while what it answers stands.
static func is_held(kind: Kind) -> bool:
	return kind in HELD


## Lifted off its pad and tilted back, brought down hard on it, squashed, its label
## knocked down with the blow and flecks of ink thrown, and settled again.
static func _stamp(t: float) -> ThingPose:
	var made: ThingPose = ThingPose.new()
	if t < STRIKE:
		made.face = ThingPose.Face.OPEN
		var up: float = _ease(t / STAMP_TOP)
		if t >= STAMP_TOP:
			var down: float = (t - STAMP_TOP) / (STRIKE - STAMP_TOP)
			up = 1.0 - down * down
		made.offset.y = -STAMP_RISE * up
		made.turn = -STAMP_TILT * up
		return made
	made.face = ThingPose.Face.REST
	var after: float = (t - STRIKE) / (1.0 - STRIKE)
	var give: float = clampf(1.0 - after / 0.35, 0.0, 1.0)
	made.squash = Vector2(1.0 + 0.12 * give, 1.0 - 0.16 * give)
	made.offset.y = 2.0 * give
	made.jolt = STAMP_JOLT * give
	made.flecks = after if after < 1.0 else -1.0
	return made


## Lifted, tipped toward the player as for a sip, and set down with a settle.
static func _mug(t: float) -> ThingPose:
	var made: ThingPose = ThingPose.new()
	var up: float = minf(t / 0.3, 1.0) if t < 0.7 else maxf(1.0 - (t - 0.7) / 0.2, 0.0)
	made.offset.y = -MUG_LIFT * _ease(up)
	if t >= 0.3 and t < 0.7:
		made.face = ThingPose.Face.OPEN
		made.turn = -0.12 * sin((t - 0.3) / 0.4 * PI)
	if t >= 0.9 and t < 1.0:
		var settle: float = sin((t - 0.9) / 0.1 * PI)
		made.squash = Vector2(1.0 + 0.04 * settle, 1.0 - 0.05 * settle)
	return made


## Turned over about its long axis with a small hop, the old face until it is on edge.
static func _tile(t: float) -> ThingPose:
	var made: ThingPose = ThingPose.new()
	made.pivot = Vector2(0.5, 0.5)
	# On edge it still shows its thickness.
	made.squash.y = maxf(absf(cos(t * PI)), TILE_EDGE)
	made.offset.y = -8.0 * sin(t * PI)
	if t < 0.5:
		made.face = ThingPose.Face.BEFORE
	if t >= 1.0:
		made.squash.y = 1.0
	return made


## A damped swing about pivot, swings times over the clock, ending still.
static func _swing(t: float, reach: float, swings: float, pivot: Vector2) -> ThingPose:
	var made: ThingPose = ThingPose.new()
	made.pivot = pivot
	if t < 1.0:
		made.turn = reach * sin(t * swings * TAU) * (1.0 - t)
	return made


## Squeezed by grow across and down at the middle of the clock and let go.
static func _squeeze(t: float, grow: Vector2) -> ThingPose:
	var made: ThingPose = ThingPose.new()
	if t < 1.0:
		made.squash = Vector2.ONE + grow * sin(t * PI)
	return made


## A held motion at share t of the way to its end: the spectacles unfold and spread, the
## booklet's cover lifts as it settles, the dish is pulled toward the player. Neither rises
## past its open picture, so each keeps clear of the plate above (fix 11).
static func _held(kind: Kind, t: float) -> ThingPose:
	var made: ThingPose = ThingPose.new()
	if t <= 0.0:
		return made
	var e: float = _ease(t)
	match kind:
		Kind.SPECTACLES:
			made.squash = Vector2(1.0 + SPECTACLES_SPREAD * e, 1.0)
			made.face = ThingPose.Face.OPEN if t > STRIKE else ThingPose.Face.REST
		Kind.BOOKLET:
			made.turn = -0.05 * e
			made.squash = Vector2(1.0, 1.0 - BOOKLET_SETTLE * e)
			made.face = ThingPose.Face.OPEN if t > STRIKE else ThingPose.Face.REST
		Kind.DISH:
			made.offset.y = 10.0 * e
			made.squash = Vector2.ONE * (1.0 + 0.04 * e)
	return made


static func _ease(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)
