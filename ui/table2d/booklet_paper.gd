class_name BookletPaper
extends RefCounted
## Draws the open Rules booklet: its shadow on the desk, a red cloth cover around the pages,
## stacked page edges at each page's outer side and foot, two pages of the game's paper and the
## fold's shade down the spine. Outer corners are rounded (PaperCut) and square at the spine;
## wear follows BowlGrime.wear().

## Factor by which the cover's corner radii exceed a sheet's.
const COVER_ROUND: float = 1.4


## Draws the booklet on `canvas`, with pages filling `size` and the cover extending past them.
static func draw(canvas: CanvasItem, size: Vector2) -> void:
	var desk: DeskTop = TableDesk.DESK
	var whole: Rect2 = Rect2(Vector2.ZERO, size)
	var bound: Rect2 = whole.grow(desk.cover)
	var cover_radii: Array[float] = []
	for radius: float in PaperCut.SHEET_CORNERS:
		cover_radii.append(radius * COVER_ROUND)
	var shadow_shape: PackedVector2Array = PaperCut.rounded(
		Rect2(bound.position + desk.booklet_drop, bound.size), cover_radii
	)
	canvas.draw_colored_polygon(shadow_shape, desk.booklet_shadow)
	_cover(canvas, bound, cover_radii)
	var half: float = size.x / 2.0
	var paper: StyleBox = ScreenKit.paper_style(0)
	for page_left: float in [0.0, half]:
		var page: Rect2 = Rect2(page_left, 0.0, half, size.y)
		var corners: Array[float] = _page_corners(page_left > 0.0)
		_stack(canvas, page, page_left > 0.0, corners)
		paper.draw(canvas.get_canvas_item(), page)
	for page_left: float in [0.0, half]:
		var edge: PackedVector2Array = PaperCut.rounded(
			Rect2(page_left, 0.0, half, size.y), _page_corners(page_left > 0.0)
		)
		edge.append(edge[0])
		canvas.draw_polyline(edge, desk.page_edge, 1.0, true)
	_fold(canvas, half, size.y)


## Corner radii of a page, clockwise from the top left: rounded on the outer side, square at
## the spine.
static func _page_corners(right: bool) -> Array[float]:
	var cut: Array[float] = PaperCut.SHEET_CORNERS
	if right:
		return [0.0, cut[1], cut[2], 0.0]
	return [cut[0], 0.0, 0.0, cut[3]]


## Draws the cloth cover with rounded `corners`: colour darkened with wear, a weave of faint
## lines inside the outline, and a darker worn edge.
static func _cover(canvas: CanvasItem, bound: Rect2, corners: Array[float]) -> void:
	var desk: DeskTop = TableDesk.DESK
	var wear_level: float = BowlGrime.wear()
	var cloth: Color = desk.cover_cloth.darkened(0.35 * wear_level)
	var shape: PackedVector2Array = PaperCut.rounded(bound, corners)
	canvas.draw_colored_polygon(shape, cloth)
	var weave: Color = Color(cloth.darkened(0.25), 0.35)
	var step: float = 3.0
	var line_x: float = bound.position.x + step
	var max_radius: float = float(corners.max())
	while line_x < bound.end.x:
		# Lines near a side start and stop short of the rounded corners.
		var side_distance: float = minf(line_x - bound.position.x, bound.end.x - line_x)
		var inset: float = 0.0
		if side_distance < max_radius:
			inset = (
				max_radius
				- sqrt(
					maxf(
						(
							max_radius * max_radius
							- (max_radius - side_distance) * (max_radius - side_distance)
						),
						0.0
					)
				)
			)
		canvas.draw_line(
			Vector2(line_x, bound.position.y + inset),
			Vector2(line_x, bound.end.y - inset),
			weave,
			1.0
		)
		line_x += step
	var edge: PackedVector2Array = shape.duplicate()
	edge.append(shape[0])
	canvas.draw_polyline(edge, desk.cover_edge, 2.0, true)
	var inner: PackedVector2Array = PaperCut.rounded(bound.grow(-3.0), corners)
	inner.append(inner[0])
	canvas.draw_polyline(inner, Color(desk.cover_edge, 0.4), 1.0, true)


## Draws the page edges stacked under `page` at its outer side and foot, each offset a little
## further and rounded like the page.
static func _stack(canvas: CanvasItem, page: Rect2, right: bool, corners: Array[float]) -> void:
	var desk: DeskTop = TableDesk.DESK
	var edge: Color = RoomKit.paper().darkened(0.18)
	var line: Color = desk.page_edge
	for index: int in range(desk.page_stack.x, 0, -1):
		var offset: float = float(index * desk.page_stack.y)
		var under: Rect2 = Rect2(
			page.position + Vector2(offset if right else -offset, offset), page.size
		)
		var shape: PackedVector2Array = PaperCut.rounded(under, corners)
		canvas.draw_colored_polygon(shape, edge)
		shape.append(shape[0])
		canvas.draw_polyline(shape, line, 1.0, true)


## Draws the shade down the spine, darkest at the fold and fading out over the spine's width
## on each side.
static func _fold(canvas: CanvasItem, half: float, page_height: float) -> void:
	var desk: DeskTop = TableDesk.DESK
	var steps: int = 12
	for step: int in steps:
		var share: float = 1.0 - float(step) / steps
		var shade: Color = Color(desk.spine_shade, desk.spine_shade.a * share * share)
		var strip_offset: float = desk.spine * step / steps
		var strip_width: float = desk.spine / steps
		canvas.draw_rect(Rect2(half + strip_offset, 0.0, strip_width, page_height), shade)
		canvas.draw_rect(
			Rect2(half - strip_offset - strip_width, 0.0, strip_width, page_height), shade
		)
