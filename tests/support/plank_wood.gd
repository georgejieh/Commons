class_name PlankWood
extends RefCounted
## A painted plank's clear wood, measured from its painting for tests (ADR 0045): across,
## from the right of its nails to where its point begins, and down, the rows its wood
## fills between them. Each plank is sawn a little differently, so a word is held to the
## wood its own painting shows and not to the control's box.

## A nail's head, and the stain under it, are darker than this, as luminance.
const DARK: float = 0.3
## A column holds a nail where this many of its pixels are that dark.
const HEAD: int = 3
## The shares of a plank's length its nails lie within.
const NAILS: Vector2 = Vector2(0.057, 0.315)
## The shares of a plank's length that are its plain body.
const BODY: Vector2 = Vector2(0.3, 0.8)
## The point has begun where the wood is more than this many pixels shorter than the body.
const TAPER: int = 3
## Rows this near the wood's edges hold its outline, which is not a nail.
const EDGE: int = 6


## The clear wood of a plank's painting, in the painting's pixels.
static func clear(painting: Image) -> Rect2:
	var wide: int = painting.get_width()
	var tops: PackedInt32Array = []
	var feet: PackedInt32Array = []
	for x: int in wide:
		var top: int = -1
		var foot: int = -1
		for y: int in painting.get_height():
			if painting.get_pixel(x, y).a > 0.5:
				top = y if top < 0 else top
				foot = y
		tops.append(top)
		feet.append(foot)
	var from: int = int(BODY.x * wide)
	var to: int = int(BODY.y * wide)
	var top_row: int = _middle(tops.slice(from, to))
	var foot_row: int = _middle(feet.slice(from, to))
	var point: int = to
	while point < wide and feet[point] - tops[point] >= foot_row - top_row - TAPER:
		point += 1
	var nails: int = 0
	for x: int in range(int(NAILS.x * wide), int(NAILS.y * wide)):
		var dark: int = 0
		for y: int in range(top_row + EDGE, foot_row - EDGE + 1):
			var paint: Color = painting.get_pixel(x, y)
			dark += 1 if paint.a > 0.5 and paint.get_luminance() < DARK else 0
		nails = x + 1 if dark >= HEAD else nails
	return Rect2(nails, top_row, point - nails, foot_row + 1 - top_row)


## Where that wood lies on a board of a size drawn from the painting, in the board's own
## pixels: the painting is drawn to the board's height with its bleed outside the board,
## its ends at their own size and its middle as long as the board needs.
static func on_board(wood: Rect2, art: Vector2, bleed: Vector4, board: Vector2) -> Rect2:
	var scale: float = board.y / (art.y - bleed.y - bleed.w)
	var lies: Rect2 = Rect2((wood.position - Vector2(bleed.x, bleed.y)) * scale, Vector2.ZERO)
	lies.end = Vector2(
		board.x - (art.x - bleed.z - wood.end.x) * scale, (wood.end.y - bleed.y) * scale
	)
	return lies


## The ground the largest words can take on a plank named, in its painting's pixels: its
## clear wood as the page has it, less the clear wood the page keeps at each end of the
## longest words, and less its upper and lower eighths.
static func words_ground(plank: String, page: TitlePage) -> Rect2i:
	var wood: Rect2 = page.plank_wood[RoomParts.PLANKS.find(plank)]
	var bleed: Vector4 = RoomKit.part(plank).bleed
	var tall: float = RoomKit.art(plank).get_height() - bleed.y - bleed.w
	var ends: float = (page.plank_inset.x + page.plank_inset.y) / 2.0 * tall / page.plank_height
	var edge: float = wood.size.y * 0.125
	return Rect2i(wood.grow_individual(-ends, -edge, -ends, -edge))


## The middle value of a list.
static func _middle(values: PackedInt32Array) -> int:
	var sorted: PackedInt32Array = values.duplicate()
	sorted.sort()
	return sorted[sorted.size() >> 1]
