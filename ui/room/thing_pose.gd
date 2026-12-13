class_name ThingPose
extends RefCounted
## State of a desk prop at one point of its motion: offset, turn and squash about a pivot, the
## picture shown, label jolt and ink fleck progress. A pose at rest changes nothing.

## Which of a prop's pictures the pose shows.
enum Face { KEEP, REST, OPEN, BEFORE }

## Number of ink flecks a stamp throws.
const FLECKS: int = 7
## Diameter of an ink fleck, in pixels.
const FLECK_SIZE: float = 5.0
## Distance the flecks fly from the pad, in pixels.
const FLECK_REACH: float = 18.0

## Offset of the prop, in pixels.
var offset: Vector2 = Vector2.ZERO
## Rotation about the pivot, in radians.
var turn: float = 0.0
## Scale about the pivot; below 1 on an axis is squashed.
var squash: Vector2 = Vector2.ONE
## Pivot as a fraction of the prop's box; (0.5, 1) is the bottom centre.
var pivot: Vector2 = Vector2(0.5, 1.0)
## Picture shown: unchanged, rest, open, or the face before the prop was turned over.
var face: Face = Face.KEEP
## Distance the prop's label is knocked down, in pixels, as by a stamp's blow.
var jolt: float = 0.0
## Progress of the flecks' flight from 0 to 1; below 0 means none.
var flecks: float = -1.0


## True when the pose changes nothing about how the prop is drawn.
func is_rest() -> bool:
	return (
		offset.is_zero_approx()
		and is_zero_approx(turn)
		and squash.is_equal_approx(Vector2.ONE)
		and face == Face.KEEP
		and flecks < 0.0
		and is_zero_approx(jolt)
	)


## Returns the pose as a transform for a prop drawn in `box`.
func transform_in(box: Rect2) -> Transform2D:
	var about: Vector2 = box.position + box.size * pivot
	var posed: Transform2D = Transform2D(turn, squash, 0.0, about + offset)
	return posed * Transform2D(0.0, -about)


## Draws red ink flecks flying out from the pad's edge in `box`; `share` is the flight progress.
static func draw_flecks(canvas_item: RID, box: Rect2, share: float) -> void:
	var ink: Color = ScreenKit.SEAL
	ink.a = 1.0 - share
	var foot: Vector2 = box.position + Vector2(box.size.x / 2.0, box.size.y * 0.85)
	for index: int in FLECKS:
		var lean: float = lerpf(-2.6, -0.5, float(index) / float(FLECKS - 1))
		var reach: float = FLECK_REACH * (0.6 + 0.1 * float(index % 3))
		var travel: Vector2 = Vector2(cos(lean), sin(lean)) * reach * share
		travel.y += 30.0 * share * share
		var spread: float = box.size.x * 0.45 * signf(cos(lean))
		RenderingServer.canvas_item_add_circle(
			canvas_item, foot + Vector2(spread, 0.0) + travel, FLECK_SIZE / 2.0, ink
		)
