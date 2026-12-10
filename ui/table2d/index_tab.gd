class_name IndexTab
extends RefCounted
## The Rules booklet's index tabs (ADR 0046, fix 15b): fore-edge tabs, as on an address
## book, down the right edge of the right-hand page one under another in the parts' order,
## each the tongue of a leaf put out past the page block over the cover's edge. The open
## part's tab is the page's own paper and is joined to the page: its paper runs over the
## page's worn rim, so no line lies between them, and the page's edge line runs out round
## it. The others are leaves further down the block, a shade darker and tab_shorter
## shorter, their inner ends tucked under the page's edge with its soft shadow on them.
## Each tab's outer end is cut round as the sheets are (PaperCut). Words run level, on two
## lines where one would stand wider than tab_words. The tabs are buttons over the tongues
## the booklet draws; nothing of them lies on a page.

## How much darker a closed tab's paper is than the page's.
const CLOSED_SHADE: float = 0.14
## How much darker a closed tab is under the hand.
const HOVER_SHADE: float = 0.07
## How dark the page's soft shadow is where it leaves the page's edge.
const SHADOW_INK: Color = Color(0.2, 0.12, 0.05, 0.32)
## The steps the page's shadow fades in.
const SHADOW_STEPS: int = 6
## The seed of each tab's wear, so the same frame is drawn every time.
const SEED: int = 4613

static var _paper: Dictionary[Texture2D, Color] = {}


## Dresses tab as an index tab: no box of its own, since the booklet draws its paper, and its
## words in ink, set from the left of the tongue.
static func dress(tab: Button) -> void:
	var desk: DeskTop = TableDesk.DESK
	var room: StyleBoxEmpty = StyleBoxEmpty.new()
	room.content_margin_left = desk.tab_pad.x
	room.content_margin_right = desk.tab_pad.x
	room.content_margin_top = desk.tab_pad.y
	room.content_margin_bottom = desk.tab_pad.y
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		tab.add_theme_stylebox_override(state, room)
	for state: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"
	]:
		tab.add_theme_color_override(state, ScreenKit.INK)
	tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Stands tabs down the fore-edge at page_end, the right page's edge in the booklet's
## pixels, one under another from tab_from, each as wide as the widest words need up to
## tab_words; returns how far they reach past the page.
static func lay(tabs: Array[Button], page_end: float) -> float:
	var desk: DeskTop = TableDesk.DESK
	var words: float = 0.0
	for tab: Button in tabs:
		var font: Font = tab.get_theme_font("font")
		var px: int = tab.get_theme_font_size("font_size")
		var across: float = font.get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		words = maxf(words, minf(ceilf(across), desk.tab_words))
	var reach: float = words + desk.tab_pad.x * 2.0
	var top: float = desk.tab_from
	for tab: Button in tabs:
		var tall: float = _words_tall(tab, words) + desk.tab_pad.y * 2.0
		tab.custom_minimum_size = Vector2(reach, tall)
		tab.position = Vector2(page_end, top)
		tab.size = Vector2(reach, tall)
		top += tall + desk.tab_gap
	return reach


## How tall tab's words stand wrapped at wide.
static func _words_tall(tab: Button, wide: float) -> float:
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.add_string(tab.text, tab.get_theme_font("font"), tab.get_theme_font_size("font_size"))
	paragraph.width = wide
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	return paragraph.get_size().y


## The paper drawn for tab, open or not: an open one from the page's rim, a closed one from
## under the page, tab_shorter short of the open one's end.
static func paper_rect(tab: Control, open: bool) -> Rect2:
	var desk: DeskTop = TableDesk.DESK
	var from: float = desk.tab_join if open else desk.tab_tuck
	var short: float = 0.0 if open else desk.tab_shorter
	var at: Rect2 = Rect2(tab.position, tab.size)
	return Rect2(at.position.x - from, at.position.y, at.size.x + from - short, at.size.y)


## A tab's paper outline: square at its inner end, its outer corners cut round.
static func outline(paper: Rect2) -> PackedVector2Array:
	var cut: Array[float] = PaperCut.SHEET_CORNERS
	return PaperCut.rounded(paper, [0.0, cut[1], cut[2], 0.0])


## The open tab's edge line, from where it leaves the page's edge round its outer end and back
## to the page's edge: none of it along the join.
static func open_edge(paper: Rect2, page_end: float) -> PackedVector2Array:
	var line: PackedVector2Array = [Vector2(page_end, paper.position.y)]
	var shape: PackedVector2Array = outline(paper)
	for at: Vector2 in shape.slice(1, shape.size() - 1):
		line.append(at)
	line.append(Vector2(page_end, paper.end.y))
	return line


## The page's own paper beside its edge: the sheets' paper of the stage between its printed
## rule and its worn rim, read once from each stage's paper.
static func page_paper() -> Color:
	var art: Texture2D = ScreenKit.paper_style(0).texture
	if _paper.has(art):
		return _paper[art]
	var made: Color = RoomKit.paper()
	var image: Image = art.get_image() if art != null else null
	if image != null and not image.is_empty():
		if image.is_compressed():
			image.decompress()
		made = _strip_mean(image)
	_paper[art] = made
	return made


## The paper's own colour where the open tab meets it: its column beside the join, at the
## right of its border, which is drawn a pixel for a pixel, over the middle of its rows.
static func _strip_mean(image: Image) -> Color:
	var rows: Vector2i = Vector2i(
		int(image.get_height() / 4.0), int(image.get_height() * 3.0 / 4.0)
	)
	return _column(image, image.get_width() - roundi(TableDesk.DESK.tab_join) - 1, rows)


## The mean colour of one column of image over rows.
static func _column(image: Image, x: int, rows: Vector2i) -> Color:
	var sum: Color = Color(0, 0, 0, 0)
	for y: int in range(rows.x, rows.y):
		sum += image.get_pixel(x, y)
	var count: float = float(rows.y - rows.x)
	return Color(sum.r / count, sum.g / count, sum.b / count, 1.0)


## The closed tabs, drawn before the page block so their inner ends lie under it: each a
## shade darker than the page, worn, and its shadow on the desk where it stands past the cover.
static func draw_closed(canvas: CanvasItem, tabs: Array[Button], open: int) -> void:
	var desk: DeskTop = TableDesk.DESK
	for index: int in tabs.size():
		if index == open:
			continue
		var paper: Rect2 = paper_rect(tabs[index], false)
		var shape: PackedVector2Array = outline(paper)
		var drop: PackedVector2Array = Transform2D(0.0, desk.booklet_drop * 0.5) * shape
		canvas.draw_colored_polygon(drop, desk.booklet_shadow)
		var shade: float = HOVER_SHADE if tabs[index].is_hovered() else CLOSED_SHADE
		canvas.draw_colored_polygon(shape, page_paper().darkened(shade))
		_wear(canvas, paper, index)
		canvas.draw_polyline(shape, desk.page_edge, 1.0, true)


## The page's soft shadow across the closed tabs' inner ends, drawn after the page.
static func draw_shadow(
	canvas: CanvasItem, tabs: Array[Button], open: int, page_end: float
) -> void:
	var desk: DeskTop = TableDesk.DESK
	var step: float = desk.tab_shadow / SHADOW_STEPS
	for index: int in tabs.size():
		if index == open:
			continue
		var paper: Rect2 = paper_rect(tabs[index], false)
		for at: int in SHADOW_STEPS:
			var share: float = 1.0 - float(at) / SHADOW_STEPS
			var ink: Color = Color(SHADOW_INK, SHADOW_INK.a * share * share)
			var strip: Rect2 = Rect2(
				page_end + at * step, paper.position.y + 1.0, step, paper.size.y - 2.0
			)
			canvas.draw_rect(strip, ink)


## The open tab, drawn after the page: the page's own paper run out from its rim, worn as
## the page is, and the page's edge line run round it.
static func draw_open(canvas: CanvasItem, tabs: Array[Button], open: int, page_end: float) -> void:
	if open < 0 or open >= tabs.size():
		return
	var desk: DeskTop = TableDesk.DESK
	var paper: Rect2 = paper_rect(tabs[open], true)
	var shape: PackedVector2Array = outline(paper)
	var drop: PackedVector2Array = Transform2D(0.0, desk.booklet_drop * 0.5) * shape
	canvas.draw_colored_polygon(drop, desk.booklet_shadow)
	canvas.draw_colored_polygon(shape, page_paper())
	_wear(canvas, Rect2(page_end, paper.position.y, paper.end.x - page_end, paper.size.y), open)
	canvas.draw_polyline(open_edge(paper, page_end), desk.page_edge, 1.0, true)


## Thumbed wear on a tab: a grubby shade where thumbs take it, a few specks of foxing, more
## as the village spoils.
static func _wear(canvas: CanvasItem, paper: Rect2, index: int) -> void:
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + index
	var thumb: Rect2 = Rect2(
		paper.end.x - paper.size.y * 0.8, paper.position.y, paper.size.y * 0.6, paper.size.y
	)
	canvas.draw_rect(thumb.intersection(paper), Color(BowlGrime.TEA, 0.05 + 0.08 * worn))
	for _speck: int in 2 + roundi(6.0 * worn):
		var at: Vector2 = paper.position + Vector2(rng.randf(), rng.randf()) * paper.size
		canvas.draw_circle(at, rng.randf_range(0.5, 1.4), Color(BowlGrime.TEA, 0.3 + 0.3 * worn))
