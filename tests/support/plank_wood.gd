class_name PlankWood
extends RefCounted
## Measures a painted plank's clear wood from its painting: horizontally from past the nails
## to where the point begins, vertically the rows the wood fills. Planks differ, so text is
## checked against the painting's wood, not the control's box.

## Luminance below which a pixel is a nail head or its stain.
const DARK: float = 0.3
## A column holds a nail if this many of its pixels are that dark.
const HEAD: int = 3
## Range of a plank's length, as shares, in which its nails lie.
const NAILS: Vector2 = Vector2(0.057, 0.315)
## Range of a plank's length, as shares, that is its straight body.
const BODY: Vector2 = Vector2(0.3, 0.8)
## The point begins where the wood is more than this many pixels shorter than the body.
const TAPER: int = 3
## Rows within this many pixels of the wood's edges are outline, not nails.
const EDGE: int = 6


## Returns the clear wood rect of a plank's painting, in the painting's pixels.
static func clear(painting: Image) -> Rect2:
	var plank_width: int = painting.get_width()
	var tops: PackedInt32Array = []
	var feet: PackedInt32Array = []
	for x: int in plank_width:
		var top: int = -1
		var foot: int = -1
		for y: int in painting.get_height():
			if painting.get_pixel(x, y).a > 0.5:
				top = y if top < 0 else top
				foot = y
		tops.append(top)
		feet.append(foot)
	var body_start: int = int(BODY.x * plank_width)
	var body_end: int = int(BODY.y * plank_width)
	var top_row: int = _middle(tops.slice(body_start, body_end))
	var foot_row: int = _middle(feet.slice(body_start, body_end))
	var point: int = body_end
	while point < plank_width and feet[point] - tops[point] >= foot_row - top_row - TAPER:
		point += 1
	var nails: int = 0
	for x: int in range(int(NAILS.x * plank_width), int(NAILS.y * plank_width)):
		var dark: int = 0
		for y: int in range(top_row + EDGE, foot_row - EDGE + 1):
			var paint: Color = painting.get_pixel(x, y)
			dark += 1 if paint.a > 0.5 and paint.get_luminance() < DARK else 0
		nails = x + 1 if dark >= HEAD else nails
	return Rect2(nails, top_row, point - nails, foot_row + 1 - top_row)


## Returns where `wood` lies on a board of size `board`, in board pixels. The painting is
## scaled to the board's height with `bleed` outside it; its ends keep their size and its
## middle stretches.
static func on_board(wood: Rect2, art: Vector2, bleed: Vector4, board: Vector2) -> Rect2:
	var scale: float = board.y / (art.y - bleed.y - bleed.w)
	var board_wood: Rect2 = Rect2((wood.position - Vector2(bleed.x, bleed.y)) * scale, Vector2.ZERO)
	board_wood.end = Vector2(
		board.x - (art.x - bleed.z - wood.end.x) * scale, (wood.end.y - bleed.y) * scale
	)
	return board_wood


## Returns the area, in painting pixels, available to the largest words on plank `plank`: the
## page's clear wood minus the margin kept at each end and the top and bottom eighths.
static func words_ground(plank: String, page: TitlePage) -> Rect2i:
	var wood: Rect2 = page.plank_wood[RoomParts.PLANKS.find(plank)]
	var bleed: Vector4 = RoomKit.part(plank).bleed
	var painted_height: float = RoomKit.art(plank).get_height() - bleed.y - bleed.w
	var end_margin: float = (
		(page.plank_inset.x + page.plank_inset.y) / 2.0 * painted_height / page.plank_height
	)
	var edge_margin: float = wood.size.y * 0.125
	return Rect2i(wood.grow_individual(-end_margin, -edge_margin, -end_margin, -edge_margin))


## Returns the median of `values`.
static func _middle(values: PackedInt32Array) -> int:
	var sorted: PackedInt32Array = values.duplicate()
	sorted.sort()
	return sorted[sorted.size() >> 1]
