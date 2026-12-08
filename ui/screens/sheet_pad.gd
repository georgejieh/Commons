class_name SheetPad
extends RefCounted
## One padding inside a dialog's sheet: what stands on a verdict, summary, notice
## or menu sheet keeps the same clear room inside the sheet's printed inner rule as the
## page sheets keep, so no headline, line or tile touches the rule. The sheet keeps its
## card stock and border; only the room inside grows.

## How far in from its edge, in pixels, the card stock's printed lines end.
const RULE: int = 17
## The clear room, in pixels, kept inside the printed lines.
const CLEAR: int = 13
## The whole padding inside a dialog's sheet: the printed lines and the clear room together.
const INSET: int = RULE + CLEAR
## How wide a sheet over the notice wall's board stands: past the board's right edge.
const BOARD_WIDTH: float = 1040.0
## The wall's blank board, as shares of the picture, for tests.
const BOARD: Rect2 = Rect2(0.05, 0.1, 0.33, 0.8)


## Gives a sheet (a ScreenKit card's panel) the dialog padding on every side.
static func apply(panel: Control) -> void:
	panel.add_theme_stylebox_override("panel", ScreenKit.paper_style(INSET))


## The same for the sheet holding column, as ScreenKit.card makes it.
static func column(sheet: VBoxContainer) -> VBoxContainer:
	apply(ScreenKit.card_panel(sheet))
	return sheet


## A dialog sheet over the notice wall, for a verdict or a record read between rounds:
## down the left side, over the wall's own blank board, so no empty board shows beside
## it, at the page's least margin so a taller window's crop shows no strip of it either,
## with what is on it in the sheet's middle.
static func over_board(root: Control, width: float) -> VBoxContainer:
	var sheet: VBoxContainer = ScreenKit.side_sheet(root, ScreenKit.ART.notice_wall, width)
	sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	var panel: Control = ScreenKit.card_panel(sheet)
	panel.offset_left = PageFit.LEAST_PAGE_MARGIN
	panel.offset_right = PageFit.LEAST_PAGE_MARGIN + width
	return column(sheet)


## The room inside a sheet's printed inner rule on screen, for a sheet drawn in panel.
static func inner_frame(panel: Control) -> Rect2:
	return panel.get_global_rect().grow(-RULE)


## The four strips of a sheet's frame, from its paper's edge in to its inner rule: what
## stands over none of them lies wholly inside the rule or wholly off the sheet.
static func frame_bands(paper: Rect2, inner: Rect2) -> Array[Rect2]:
	return [
		Rect2(paper.position, Vector2(paper.size.x, inner.position.y - paper.position.y)),
		Rect2(paper.position.x, inner.end.y, paper.size.x, paper.end.y - inner.end.y),
		Rect2(paper.position, Vector2(inner.position.x - paper.position.x, paper.size.y)),
		Rect2(inner.end.x, paper.position.y, paper.end.x - inner.end.x, paper.size.y),
	]
