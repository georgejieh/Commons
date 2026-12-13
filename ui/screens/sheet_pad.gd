class_name SheetPad
extends RefCounted
## Padding for dialog sheets (verdict, summary, notice, menu): content keeps clear space
## inside the sheet's printed inner rule so nothing touches it.

## Distance in pixels from the sheet's edge to its printed inner rule.
const RULE: int = 17
## Clear space in pixels kept inside the printed rule.
const CLEAR: int = 13
## Total padding inside a dialog sheet: `RULE` plus `CLEAR`.
const INSET: int = RULE + CLEAR
## Width in pixels of a sheet over the notice wall's board; extends past the board's right edge.
const BOARD_WIDTH: float = 1040.0
## The wall's blank board as fractions of the picture, for tests.
const BOARD: Rect2 = Rect2(0.05, 0.1, 0.33, 0.8)


## Applies the dialog padding to `panel` (a ScreenKit card's panel).
static func apply(panel: Control) -> void:
	panel.add_theme_stylebox_override("panel", ScreenKit.paper_style(INSET))


## Applies the dialog padding to the panel of `sheet` (from ScreenKit.card); returns `sheet`.
static func column(sheet: VBoxContainer) -> VBoxContainer:
	apply(ScreenKit.card_panel(sheet))
	return sheet


## Dialog sheet over the notice wall, down the left side over its blank board, with its
## content centred vertically. Used for verdicts and records read between rounds.
static func over_board(root: Control, width: float) -> VBoxContainer:
	var sheet: VBoxContainer = ScreenKit.side_sheet(root, ScreenKit.ART.notice_wall, width)
	sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	var panel: Control = ScreenKit.card_panel(sheet)
	panel.offset_left = PageFit.LEAST_PAGE_MARGIN
	panel.offset_right = PageFit.LEAST_PAGE_MARGIN + width
	return column(sheet)


## Screen rect inside the printed inner rule of the sheet drawn in `panel`.
static func inner_frame(panel: Control) -> Rect2:
	return panel.get_global_rect().grow(-RULE)


## The four strips between the sheet's outer edge (`paper`) and its inner rule (`inner`).
## A control overlapping none of them is wholly inside the rule or off the sheet.
static func frame_bands(paper: Rect2, inner: Rect2) -> Array[Rect2]:
	return [
		Rect2(paper.position, Vector2(paper.size.x, inner.position.y - paper.position.y)),
		Rect2(paper.position.x, inner.end.y, paper.size.x, paper.end.y - inner.end.y),
		Rect2(paper.position, Vector2(inner.position.x - paper.position.x, paper.size.y)),
		Rect2(inner.end.x, paper.position.y, paper.end.x - inner.end.x, paper.size.y),
	]
