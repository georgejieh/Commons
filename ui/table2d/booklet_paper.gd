class_name BookletPaper
extends RefCounted
## How the open Rules booklet is drawn (ADR 0046): its shadow on the desk, a red cloth
## cover showing round the pages, the stacked edges of the pages under each page at its
## outer side and foot, two pages of the game's own paper, and the fold's shade down the
## spine. Worn as the village spoils, as every paper is.


## Draws the booklet whose pages fill size on canvas, its cover reaching past them.
static func draw(canvas: CanvasItem, size: Vector2) -> void:
	var desk: DeskTop = TableDesk.DESK
	var whole: Rect2 = Rect2(Vector2.ZERO, size)
	var bound: Rect2 = whole.grow(desk.cover)
	canvas.draw_rect(Rect2(bound.position + desk.booklet_drop, bound.size), desk.booklet_shadow)
	_cover(canvas, bound)
	var half: float = size.x / 2.0
	var paper: StyleBox = ScreenKit.paper_style(0)
	for left: float in [0.0, half]:
		var page: Rect2 = Rect2(left, 0.0, half, size.y)
		_stack(canvas, page, left > 0.0)
		paper.draw(canvas.get_canvas_item(), page)
		canvas.draw_rect(page, desk.page_edge, false, 1.0)
	_fold(canvas, half, size.y)


## The cloth: its colour darkened as the village spoils, a weave of faint lines, and a
## darker worn edge.
static func _cover(canvas: CanvasItem, bound: Rect2) -> void:
	var desk: DeskTop = TableDesk.DESK
	var worn: float = BowlGrime.wear()
	var cloth: Color = desk.cover_cloth.darkened(0.35 * worn)
	canvas.draw_rect(bound, cloth)
	var weave: Color = Color(cloth.darkened(0.25), 0.35)
	var step: float = 3.0
	var across: float = bound.position.x
	while across < bound.end.x:
		canvas.draw_line(
			Vector2(across, bound.position.y), Vector2(across, bound.end.y), weave, 1.0
		)
		across += step
	canvas.draw_rect(bound, desk.cover_edge, false, 2.0)
	canvas.draw_rect(bound.grow(-3.0), Color(desk.cover_edge, 0.4), false, 1.0)


## The edges of the pages under page, at its outer side and its foot, each a little out
## from the last.
static func _stack(canvas: CanvasItem, page: Rect2, right: bool) -> void:
	var desk: DeskTop = TableDesk.DESK
	var edge: Color = RoomKit.paper().darkened(0.18)
	var line: Color = desk.page_edge
	for index: int in range(desk.page_stack.x, 0, -1):
		var out: float = float(index * desk.page_stack.y)
		var under: Rect2 = Rect2(page.position + Vector2(out if right else -out, out), page.size)
		canvas.draw_rect(under, edge)
		canvas.draw_rect(under, line, false, 1.0)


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
