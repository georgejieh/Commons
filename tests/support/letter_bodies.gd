class_name LetterBodies
extends RefCounted
## Finds the bounding box of lettered art's letter bodies, excluding runs of paint, so tests
## can check lettering stays in place from stage to stage.

## A row belongs to the bodies if it has this share of the fullest row's paint.
const FULL: float = 0.35
## A column belongs to the bodies if it has this many paint pixels in those rows.
const STROKE: int = 3


## Returns the box of the lettering's bodies: the rows holding at least FULL of the fullest
## row's paint, and the columns those rows' paint spans.
static func box(paint: Image) -> Rect2i:
	var rows: PackedInt32Array = []
	var fullest: int = 0
	for y: int in paint.get_height():
		var inked: int = 0
		for x: int in paint.get_width():
			inked += 1 if paint.get_pixel(x, y).a > 0.5 else 0
		rows.append(inked)
		fullest = maxi(fullest, inked)
	var top: int = -1
	var foot: int = -1
	for y: int in rows.size():
		if rows[y] >= FULL * fullest:
			top = y if top < 0 else top
			foot = y
	var left: int = -1
	var right: int = -1
	for x: int in paint.get_width():
		var inked: int = 0
		for y: int in range(top, foot + 1):
			inked += 1 if paint.get_pixel(x, y).a > 0.5 else 0
		if inked >= STROKE:
			left = x if left < 0 else left
			right = x
	return Rect2i(left, top, right - left + 1, foot - top + 1)
