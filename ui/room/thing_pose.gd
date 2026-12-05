class_name ThingPose
extends RefCounted
## Where a thing on the desk is at one point of its motion (ADR 0046's amendment of
## 2026-12-05): moved, turned and squashed about a pivot, the face it shows, and how far
## the ink flecks a stamp throws have flown. A pose at rest changes nothing.

## Which of a thing's pictures the pose shows.
enum Face { KEEP, REST, OPEN, BEFORE }

## Where the thing is moved to, in pixels.
var offset: Vector2 = Vector2.ZERO
## How far it is turned, in radians, about its pivot.
var turn: float = 0.0
## How it is stretched about its pivot: under 1 across or down is squashed.
var squash: Vector2 = Vector2.ONE
## The point it turns and squashes about, as a share of its box: (0.5, 1) is its foot.
var pivot: Vector2 = Vector2(0.5, 1.0)
## The picture shown: as the thing would show it, at rest, opened, or the face it had
## before it was turned over.
var face: Face = Face.KEEP
## How far the flecks have flown, from 0 to 1, or below 0 for none.
var flecks: float = -1.0


## True when the pose moves nothing and shows the thing as it would be shown.
func is_rest() -> bool:
	return (
		offset.is_zero_approx()
		and is_zero_approx(turn)
		and squash.is_equal_approx(Vector2.ONE)
		and face == Face.KEEP
		and flecks < 0.0
	)


## The pose as a transform for a thing drawn in box.
func transform_in(box: Rect2) -> Transform2D:
	var about: Vector2 = box.position + box.size * pivot
	var made: Transform2D = Transform2D(turn, squash, 0.0, about + offset)
	return made * Transform2D(0.0, -about)
