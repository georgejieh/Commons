class_name PaperCut
extends RefCounted
## Rounds the corners of paper and card stock. The art paints rounded corners on a square
## ground; the cut clears the ground outside them. Each corner has its own radius, and the
## cut edge is anti-aliased over one pixel so it is smooth at any scale.

## Cut radius of each corner of the sheet paper, in texture pixels, clockwise from the top
## left; just outside the corner the art paints.
const SHEET_CORNERS: Array[float] = [10.0, 9.0, 11.0, 9.5]
## Corner radius of each corner of a small paper drawn in code (a tag, a ticket), in
## pixels, clockwise from the top left.
const SLIP_CORNERS: Array[int] = [4, 3, 5, 4]

## Number of straight segments used to round a corner drawn in code.
const CORNER_STEPS: int = 4

static var _sheets: Dictionary[Texture2D, ImageTexture] = {}


## `paper` with its corners cut at SHEET_CORNERS; each texture is cut once and cached.
static func sheet(paper: Texture2D) -> Texture2D:
	if not _sheets.has(paper):
		var cut_paper: Texture2D = cut(paper, SHEET_CORNERS)
		if cut_paper is ImageTexture:
			_sheets[paper] = cut_paper
		return cut_paper
	return _sheets[paper]


## A small paper drawn in code, such as a tag or ticket: `fill` colour with an `edge_width`
## border in `edge`, with corners rounded at SLIP_CORNERS.
static func slip(fill: Color, edge: Color, edge_width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = fill.a > 0.0
	box.border_color = edge
	box.set_border_width_all(edge_width)
	box.anti_aliasing = true
	box.corner_radius_top_left = SLIP_CORNERS[0]
	box.corner_radius_top_right = SLIP_CORNERS[1]
	box.corner_radius_bottom_right = SLIP_CORNERS[2]
	box.corner_radius_bottom_left = SLIP_CORNERS[3]
	return box


## `art` with each corner cleared outside its radius in `radii` (texture pixels, clockwise
## from the top left); returns `art` unchanged when its pixels cannot be read.
static func cut(art: Texture2D, radii: Array[float]) -> Texture2D:
	if art == null:
		return art
	var image: Image = art.get_image()
	if image == null or image.is_empty():
		return art
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for corner: int in radii.size():
		_cut(image, corner, radii[corner])
	return ImageTexture.create_from_image(image)


## Clears the pixels outside the rounded `corner` (0 is top left, clockwise).
static func _cut(image: Image, corner: int, radius: float) -> void:
	var extent: Vector2i = image.get_size()
	var reach: int = mini(ceili(radius), mini(extent.x, extent.y))
	for near_y: int in reach:
		for near_x: int in reach:
			var pixel_centre: Vector2 = Vector2(near_x, near_y) + Vector2.ONE * 0.5
			var keep: float = clampf(
				radius - pixel_centre.distance_to(Vector2.ONE * radius) + 0.5, 0.0, 1.0
			)
			if keep >= 1.0:
				continue
			var x: int = near_x if corner in [0, 3] else extent.x - 1 - near_x
			var y: int = near_y if corner in [0, 1] else extent.y - 1 - near_y
			var color: Color = image.get_pixel(x, y)
			color.a *= keep
			image.set_pixel(x, y, color)


## The outline through `points` with each corner rounded to its radius in `radii`. Radii are
## reused in order when there are fewer than corners, and are reduced where sides are short.
## A radius of 0 keeps a corner square.
static func round_corners(points: PackedVector2Array, radii: Array[float]) -> PackedVector2Array:
	var outline: PackedVector2Array = []
	var count: int = points.size()
	for index: int in count:
		var corner: Vector2 = points[index]
		var previous: Vector2 = points[posmod(index - 1, count)]
		var following: Vector2 = points[(index + 1) % count]
		var room: float = minf(corner.distance_to(previous), corner.distance_to(following)) / 2.0
		var radius: float = minf(radii[index % radii.size()], room)
		if radius <= 0.0:
			outline.append(corner)
			continue
		var arc_start: Vector2 = corner + (previous - corner).normalized() * radius
		var arc_end: Vector2 = corner + (following - corner).normalized() * radius
		for step: int in CORNER_STEPS + 1:
			var t: float = float(step) / CORNER_STEPS
			outline.append(arc_start.lerp(corner, t).lerp(corner.lerp(arc_end, t), t))
	return outline


## A rect's outline with corners rounded to `radii`, clockwise from the top left.
static func rounded(rect: Rect2, radii: Array[float]) -> PackedVector2Array:
	var corners: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y)
	]
	return round_corners(corners, radii)
