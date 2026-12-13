class_name Sag
extends RefCounted
## Parabola for the sag of hung cloth, y = line.x * x^2 + line.y * x + line.z in picture
## pixels. Lettering on cloth follows it.


## Y position of the line at `x`.
static func y(line: Vector3, x: float) -> float:
	return (line.x * x + line.y) * x + line.z


## Angle of the line at `x`, in radians.
static func lean(line: Vector3, x: float) -> float:
	return atan(2.0 * line.x * x + line.y)


## The same line moved down by `drop`.
static func lowered(line: Vector3, drop: float) -> Vector3:
	return Vector3(line.x, line.y, line.z + drop)


## The line converted to screen space for a painting drawn at `corner` with `zoom`.
static func on_screen(line: Vector3, corner: Vector2, zoom: float) -> Vector3:
	var a: float = line.x / zoom
	return Vector3(
		a,
		line.y - 2.0 * a * corner.x,
		a * corner.x * corner.x - line.y * corner.x + zoom * line.z + corner.y
	)


## Rectangle holding a band `height` pixels deep centred on the line, from `left` to `right`.
static func box(line: Vector3, left: float, right: float, height: float) -> Rect2:
	var ends: Array[float] = [y(line, left), y(line, right)]
	var top: float = minf(ends[0], ends[1])
	var bottom: float = maxf(ends[0], ends[1])
	# The line turns between the ends where its slope is zero.
	if not is_zero_approx(line.x):
		var turn: float = -line.y / (2.0 * line.x)
		if turn > left and turn < right:
			top = minf(top, y(line, turn))
			bottom = maxf(bottom, y(line, turn))
	return Rect2(left, top - height / 2.0, right - left, bottom - top + height)
