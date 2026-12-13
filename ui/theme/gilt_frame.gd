class_name GiltFrame
extends RefCounted
## The gilt frame with a vermilion halo that marks a button, card or paper as the target of
## attention, drawn by whoever highlights it. The gilt is laid in uneven strokes, and more of
## it flakes off at each corruption stage.

## The gilt colour.
const GILT: Color = Color("f6c955")
## The dark line under the frame, so it is visible over any picture.
const UNDER: Color = Color(0.09, 0.07, 0.05, 0.6)
## The frame's stroke width, in pixels.
const WIDTH: float = 4.0
## Radius of the frame's rounded corners, in pixels.
const RADIUS: float = 10.0
## Number of passes that paint the halo.
const PASSES: int = 4
## Approximate length of each stroke, in pixels.
const STROKE: float = 16.0
## How far a stroke's thickness varies either way, as a share of the width.
const UNEVEN: float = 0.22
## The share of strokes that flake off per corruption stage.
const FLAKED_PER_STAGE: float = 0.035
## Seed for the stroke variation, so a frame always draws the same.
const SEED: int = 2617


## A closed path around `rect` with corners rounded to `radius`, in segments of about STROKE.
static func path(rect: Rect2, radius: float = RADIUS) -> PackedVector2Array:
	var corner_radius: float = minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	var points: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [
		rect.position + Vector2(corner_radius, corner_radius),
		Vector2(rect.end.x - corner_radius, rect.position.y + corner_radius),
		rect.end - Vector2(corner_radius, corner_radius),
		Vector2(rect.position.x + corner_radius, rect.end.y - corner_radius),
	]
	for corner: int in 4:
		# Each corner's arc, then the straight edge to the next corner.
		for step: int in 5:
			var angle: float = PI + corner * PI / 2.0 + step * PI / 8.0
			points.append(corners[corner] + Vector2(cos(angle), sin(angle)) * corner_radius)
		var edge_start: Vector2 = points[points.size() - 1]
		var next_corner: int = (corner + 1) % 4
		var next_angle: float = PI + next_corner * PI / 2.0
		var edge_end: Vector2 = (
			corners[next_corner] + Vector2(cos(next_angle), sin(next_angle)) * corner_radius
		)
		var strokes: int = maxi(1, roundi(edge_start.distance_to(edge_end) / STROKE))
		for step: int in range(1, strokes):
			points.append(edge_start.lerp(edge_end, float(step) / strokes))
	points.append(points[0])
	return points


## Draws the soft halo around `frame`, extending `reach` pixels past it, at `alpha` per pass.
static func halo(canvas: CanvasItem, frame: PackedVector2Array, reach: float, alpha: float) -> void:
	var color: Color = Color(CommonsTheme.STYLE.vermilion, alpha)
	for step: int in PASSES:
		var line_width: float = WIDTH + reach * 2.0 * float(PASSES - step) / PASSES
		canvas.draw_polyline(frame, color, line_width, true)


## Draws the frame stroke by stroke over a dark underline, so it is visible on paper and
## wood. `shine` is the opacity; `salt` varies the strokes between frames.
static func gild(canvas: CanvasItem, frame: PackedVector2Array, shine: float, salt: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 97 * salt
	canvas.draw_polyline(frame, Color(UNDER, UNDER.a * shine), WIDTH + 3.0, true)
	var flake_chance: float = FLAKED_PER_STAGE * ArtStages.art_stage()
	for index: int in frame.size() - 1:
		var stroke_scale: float = 1.0 + rng.randf_range(-UNEVEN, UNEVEN)
		if rng.randf() < flake_chance:
			continue
		canvas.draw_line(
			frame[index], frame[index + 1], Color(GILT, shine), WIDTH * stroke_scale, true
		)
