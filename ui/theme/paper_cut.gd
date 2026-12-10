class_name PaperCut
extends RefCounted
## Paper and card stock cut round at the corners, so no sheet or card on the table meets
## its edge in a ruler-straight square corner. The art paints a rounded, worn corner on a
## square ground; the cut clears that ground outside the painted corner. Each corner is
## cut at its own radius, as a sheet trimmed by hand, and the cut eases over a pixel so it
## is soft at any scale.

## The radius each corner of the sheets' paper (art/ui/panel_paper.png) is cut at, in its
## own pixels, clockwise from the top left: just outside the corner it paints.
const SHEET_CORNERS: Array[float] = [10.0, 9.0, 11.0, 9.5]
## The radius each corner of a small paper drawn in code (a tag, a ticket) is worn round
## to, in pixels, clockwise from the top left.
const SLIP_CORNERS: Array[int] = [4, 3, 5, 4]

## How many straight steps a corner drawn in code is worn round in.
const CORNER_STEPS: int = 4

static var _sheets: Dictionary[Texture2D, ImageTexture] = {}


## The sheets' paper of a stage, its corners cut at SHEET_CORNERS; cut once per texture.
static func sheet(paper: Texture2D) -> Texture2D:
	if not _sheets.has(paper):
		var made: Texture2D = cut(paper, SHEET_CORNERS)
		if made is ImageTexture:
			_sheets[paper] = made
		return made
	return _sheets[paper]


## A small paper drawn in code, as a tag or a ticket: fill with an edge of edge_width in
## edge, its corners worn round at SLIP_CORNERS as the sheets' are.
static func slip(fill: Color, edge: Color, edge_width: int) -> StyleBoxFlat:
	var made: StyleBoxFlat = StyleBoxFlat.new()
	made.bg_color = fill
	made.draw_center = fill.a > 0.0
	made.border_color = edge
	made.set_border_width_all(edge_width)
	made.anti_aliasing = true
	made.corner_radius_top_left = SLIP_CORNERS[0]
	made.corner_radius_top_right = SLIP_CORNERS[1]
	made.corner_radius_bottom_right = SLIP_CORNERS[2]
	made.corner_radius_bottom_left = SLIP_CORNERS[3]
	return made


## The art with its corners cleared outside a round of the given radii, in its own pixels,
## clockwise from the top left; the art itself when its pixels cannot be read.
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


## Clears the pixels of one corner outside its round, corner counted clockwise from the
## top left.
static func _cut(image: Image, corner: int, radius: float) -> void:
	var extent: Vector2i = image.get_size()
	var reach: int = mini(ceili(radius), mini(extent.x, extent.y))
	for near_y: int in reach:
		for near_x: int in reach:
			var at: Vector2 = Vector2(near_x, near_y) + Vector2.ONE * 0.5
			var keep: float = clampf(radius - at.distance_to(Vector2.ONE * radius) + 0.5, 0.0, 1.0)
			if keep >= 1.0:
				continue
			var x: int = near_x if corner in [0, 3] else extent.x - 1 - near_x
			var y: int = near_y if corner in [0, 1] else extent.y - 1 - near_y
			var color: Color = image.get_pixel(x, y)
			color.a *= keep
			image.set_pixel(x, y, color)


## The outline through points with each corner worn round to its radius in radii, taken in
## turn and from the start again when there are fewer, or less where its sides are short; a
## radius of 0 keeps a corner square, as a page's at the spine.
static func round_corners(points: PackedVector2Array, radii: Array[float]) -> PackedVector2Array:
	var made: PackedVector2Array = []
	var count: int = points.size()
	for index: int in count:
		var at: Vector2 = points[index]
		var before: Vector2 = points[posmod(index - 1, count)]
		var after: Vector2 = points[(index + 1) % count]
		var room: float = minf(at.distance_to(before), at.distance_to(after)) / 2.0
		var radius: float = minf(radii[index % radii.size()], room)
		if radius <= 0.0:
			made.append(at)
			continue
		var from: Vector2 = at + (before - at).normalized() * radius
		var to: Vector2 = at + (after - at).normalized() * radius
		for step: int in CORNER_STEPS + 1:
			var share: float = float(step) / CORNER_STEPS
			made.append(from.lerp(at, share).lerp(at.lerp(to, share), share))
	return made


## A rect's outline with its corners worn round to radii, clockwise from the top left.
static func rounded(rect: Rect2, radii: Array[float]) -> PackedVector2Array:
	var corners: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y)
	]
	return round_corners(corners, radii)
