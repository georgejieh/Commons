class_name BookletPaper
extends RefCounted
## How the open Rules booklet is drawn (ADR 0046): its shadow on the desk, a red cloth
## cover showing round the pages, the stacked edges of the pages under each page at its
## outer side and foot, two pages of the game's own paper, the fold's shade down the spine,
## and the index tabs down the right page's fore-edge (IndexTab), the closed ones under the
## page block and the open one joined to its page. The cover, the stacked edges and the
## pages are cut round at their outer corners as the sheets are (PaperCut), square only at
## the spine. Worn as the village spoils, as every paper is.

## How much rounder the cloth cover's corners are worn than a sheet's.
const COVER_ROUND: float = 1.4


## Draws the booklet whose pages fill size on canvas, its cover reaching past them, with
## tabs down its fore-edge and the tab open lying open (-1 for none).
static func draw(canvas: CanvasItem, size: Vector2, tabs: Array[Button], open: int) -> void:
	var desk: DeskTop = TableDesk.DESK
	var whole: Rect2 = Rect2(Vector2.ZERO, size)
	var bound: Rect2 = whole.grow(desk.cover)
	var cover: Array[float] = []
	for radius: float in PaperCut.SHEET_CORNERS:
		cover.append(radius * COVER_ROUND)
	var drop: PackedVector2Array = PaperCut.rounded(
		Rect2(bound.position + desk.booklet_drop, bound.size), cover
	)
	canvas.draw_colored_polygon(drop, desk.booklet_shadow)
	_cover(canvas, bound, cover)
	IndexTab.draw_closed(canvas, tabs, open)
	var half: float = size.x / 2.0
	var paper: StyleBox = ScreenKit.paper_style(0)
	for left: float in [0.0, half]:
		var page: Rect2 = Rect2(left, 0.0, half, size.y)
		var corners: Array[float] = _page_corners(left > 0.0)
		_stack(canvas, page, left > 0.0, corners)
		paper.draw(canvas.get_canvas_item(), page)
	IndexTab.draw_shadow(canvas, tabs, open, size.x)
	for left: float in [0.0, half]:
		var edge: PackedVector2Array = PaperCut.rounded(
			Rect2(left, 0.0, half, size.y), _page_corners(left > 0.0)
		)
		edge.append(edge[0])
		canvas.draw_polyline(edge, desk.page_edge, 1.0, true)
	IndexTab.draw_open(canvas, tabs, open, size.x)
	_fold(canvas, half, size.y)


## A page's corners, clockwise from the top left: the sheets' round at its outer side,
## square at the spine.
static func _page_corners(right: bool) -> Array[float]:
	var cut: Array[float] = PaperCut.SHEET_CORNERS
	if right:
		return [0.0, cut[1], cut[2], 0.0]
	return [cut[0], 0.0, 0.0, cut[3]]


## The cloth, cut round at corners: its colour darkened as the village spoils, a weave of
## faint lines inside its outline, and a darker worn edge.
static func _cover(canvas: CanvasItem, bound: Rect2, corners: Array[float]) -> void:
	var desk: DeskTop = TableDesk.DESK
	var worn: float = BowlGrime.wear()
	var cloth: Color = desk.cover_cloth.darkened(0.35 * worn)
	var shape: PackedVector2Array = PaperCut.rounded(bound, corners)
	canvas.draw_colored_polygon(shape, cloth)
	var weave: Color = Color(cloth.darkened(0.25), 0.35)
	var step: float = 3.0
	var across: float = bound.position.x + step
	var most: float = float(corners.max())
	while across < bound.end.x:
		# Inside the rounded corners: a line near a side starts and stops short of them.
		var side: float = minf(across - bound.position.x, bound.end.x - across)
		var inset: float = 0.0
		if side < most:
			inset = most - sqrt(maxf(most * most - (most - side) * (most - side), 0.0))
		canvas.draw_line(
			Vector2(across, bound.position.y + inset),
			Vector2(across, bound.end.y - inset),
			weave,
			1.0
		)
		across += step
	var edge: PackedVector2Array = shape.duplicate()
	edge.append(shape[0])
	canvas.draw_polyline(edge, desk.cover_edge, 2.0, true)
	var inner: PackedVector2Array = PaperCut.rounded(bound.grow(-3.0), corners)
	inner.append(inner[0])
	canvas.draw_polyline(inner, Color(desk.cover_edge, 0.4), 1.0, true)


## The edges of the pages under page, at its outer side and its foot, each a little out
## from the last, cut round at the page's corners.
static func _stack(canvas: CanvasItem, page: Rect2, right: bool, corners: Array[float]) -> void:
	var desk: DeskTop = TableDesk.DESK
	var edge: Color = RoomKit.paper().darkened(0.18)
	var line: Color = desk.page_edge
	for index: int in range(desk.page_stack.x, 0, -1):
		var out: float = float(index * desk.page_stack.y)
		var under: Rect2 = Rect2(page.position + Vector2(out if right else -out, out), page.size)
		var shape: PackedVector2Array = PaperCut.rounded(under, corners)
		canvas.draw_colored_polygon(shape, edge)
		shape.append(shape[0])
		canvas.draw_polyline(shape, line, 1.0, true)


## The shade down the spine, deepest at the fold and gone by spine's width each side.
static func _fold(canvas: CanvasItem, half: float, tall: float) -> void:
	var desk: DeskTop = TableDesk.DESK
	var steps: int = 12
	for step: int in steps:
		var share: float = 1.0 - float(step) / steps
		var shade: Color = Color(desk.spine_shade, desk.spine_shade.a * share * share)
		var off: float = desk.spine * step / steps
		var wide: float = desk.spine / steps
		canvas.draw_rect(Rect2(half + off, 0.0, wide, tall), shade)
		canvas.draw_rect(Rect2(half - off - wide, 0.0, wide, tall), shade)
