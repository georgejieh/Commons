class_name Sag
extends RefCounted
## A line across hung cloth, which sags between what holds it (ADR 0044): down a picture
## it is y = line.x * x² + line.y * x + line.z. Lettering set on cloth follows one, each
## letter on the line and leaning with it, so the words hang as the cloth does.


## How far down the line is at x.
static func y(line: Vector3, x: float) -> float:
	return (line.x * x + line.y) * x + line.z


## How far the line leans at x, in radians.
static func lean(line: Vector3, x: float) -> float:
	return atan(2.0 * line.x * x + line.y)


## The same line lower by drop.
static func lowered(line: Vector3, drop: float) -> Vector3:
	return Vector3(line.x, line.y, line.z + drop)


## A painting's line where the painting is drawn from corner at zoom.
static func on_screen(line: Vector3, corner: Vector2, zoom: float) -> Vector3:
	var a: float = line.x / zoom
	return Vector3(
		a,
		line.y - 2.0 * a * corner.x,
		a * corner.x * corner.x - line.y * corner.x + zoom * line.z + corner.y
	)


## The box that holds a band tall pixels deep centred on the line, from left to right.
static func box(line: Vector3, left: float, right: float, tall: float) -> Rect2:
	var ends: Array[float] = [y(line, left), y(line, right)]
	var high: float = minf(ends[0], ends[1])
	var low: float = maxf(ends[0], ends[1])
	# The line turns between the ends where its lean is nothing.
	if not is_zero_approx(line.x):
		var turn: float = -line.y / (2.0 * line.x)
		if turn > left and turn < right:
			high = minf(high, y(line, turn))
			low = maxf(low, y(line, turn))
	return Rect2(left, high - tall / 2.0, right - left, low - high + tall)
