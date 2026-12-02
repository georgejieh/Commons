class_name LetterBodies
extends RefCounted
## Where the bodies of lettered art stand, apart from the paint that runs from them
## (ADR 0045), for tests that hold lettering to one place from stage to stage.

## A row holds a body where it has this share of the paint the fullest row has.
const FULL: float = 0.35
## A column is part of the bodies where it has this many pixels of paint in those rows.
const STROKE: int = 3


## The box of a lettering's bodies: the rows that hold a good share of the paint its
## fullest row holds, and the columns those rows' paint spans.
static func box(paint: Image) -> Rect2i:
	var rows: PackedInt32Array = []
	var most: int = 0
	for y: int in paint.get_height():
		var inked: int = 0
		for x: int in paint.get_width():
			inked += 1 if paint.get_pixel(x, y).a > 0.5 else 0
		rows.append(inked)
		most = maxi(most, inked)
	var top: int = -1
	var foot: int = -1
	for y: int in rows.size():
		if rows[y] >= FULL * most:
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
