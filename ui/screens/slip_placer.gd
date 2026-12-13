class_name SlipPlacer
extends RefCounted
## Chooses where a slip (explanatory panel) goes beside the control it explains: within REACH
## of it, on the first side with room, wholly on screen and never over the control. It
## avoids other buttons, controls in the KEEP_CLEAR group and any text rects the caller
## passes, and may slide along a side to do so.

## Sides a slip may be placed on, in the order tried after the requested side.
enum Beside { ABOVE, BELOW, RIGHT, LEFT }

## Maximum distance in pixels between a slip and the control it explains.
const REACH: float = 24.0
## Distance in pixels between the spots tried along a side.
const STEP: float = 24.0
## Minimum extent in pixels of the slip that must stay level with the control when it slides.
const OVERLAP: float = 48.0
## Cost per pixel of area where the slip covers the control it explains; the highest cost.
const ON_THING: float = 1.0e9
## Cost per pixel the slip lies beyond REACH from the control.
const TOO_FAR: float = 1.0e7
## Cost per pixel of area covering a KEEP_CLEAR control; more than choosing another side.
const ON_KEPT: float = 1.0e6
## Cost per pixel of area covering another button.
const ON_BUTTON: float = 1.0e3
## Cost per pixel of area covering text the slip does not explain.
const ON_TEXT: float = ON_BUTTON
## Cost per position down the side order; sliding costs one per pixel.
const SIDE_STEP: float = 1.0e5
## Margin in pixels added around a button so a slip's edge never touches one.
const BUTTON_CLEAR: float = 4.0
## Group of controls a slip avoids like buttons.
const KEEP_CLEAR: StringName = &"slip_keep_clear"
## Group of a row at the bottom of the screen; slips for its pieces are wide and low so
## they stay within the row rather than cover the row above.
const LOW_ROW: StringName = &"slip_low_row"


## Top-left corner for a slip of `size` beside `keep`, `gap` away, preferring side `first`.
## Avoids visible buttons under `root` (except `own` and its children) and the `others`
## rects (text the slip does not explain).
static func place(
	size: Vector2,
	keep: Rect2,
	gap: float,
	screen: Rect2,
	root: Node,
	own: Node,
	first: Beside = Beside.ABOVE,
	others: Array[Rect2] = []
) -> Vector2:
	var buttons: Array[Rect2] = []
	var kept: Array[Rect2] = []
	if root != null:
		_gather(root, own, buttons)
		_gather_kept(root, kept)
	var best: Vector2 = inside(keep.position, size, screen)
	var best_score: float = INF
	var rank: int = 0
	for side: Beside in _order(first):
		for spot: Vector2 in _along(side, size, keep, gap):
			var placed: Vector2 = inside(spot, size, screen)
			var rect: Rect2 = Rect2(placed, size)
			var score: float = _cost(rect, keep, buttons, rank, spot.distance_to(placed))
			for box: Rect2 in kept:
				score += ON_KEPT * rect.intersection(box).get_area()
			for box: Rect2 in others:
				score += ON_TEXT * rect.intersection(box).get_area()
			score += (spot - _aligned(side, size, keep, gap)).length()
			if score < best_score:
				best_score = score
				best = placed
		rank += 1
	return best


## Screen rects of visible text under `root`, outside `row` and `own`; a slip explaining a
## piece of `row` avoids them.
static func texts_beyond(row: Node, root: Node, own: Node) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for node: Node in root.find_children("*", "Control", true, false):
		if not (node is Label or node is RichTextLabel):
			continue
		var text: Control = node as Control
		if row.is_ancestor_of(text) or own.is_ancestor_of(text):
			continue
		if not text.is_visible_in_tree():
			continue
		var box: Rect2 = shown_rect(text)
		if box.has_area():
			boxes.append(box)
	return boxes


## The part of `box` a slip avoids: for a one-line label, just the text width, aligned as
## the label is; for anything else, the whole box.
static func _printed(text: Control, box: Rect2) -> Rect2:
	var label: Label = text as Label
	if label == null or label.get_line_count() != 1 or label.size.x <= 0.0:
		return box
	var px: int = label.get_theme_font_size("font_size")
	var line_width: float = (
		label
		. get_theme_font("font")
		. get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		. x
	)
	var text_width: float = minf(line_width * box.size.x / label.size.x, box.size.x)
	var align_share: float = 0.0
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		align_share = 0.5
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		align_share = 1.0
	return Rect2(
		box.position.x + (box.size.x - text_width) * align_share,
		box.position.y,
		text_width,
		box.size.y
	)


## `spot` moved the least so a rect of `size` lies inside `screen`; too big keeps the top-left.
static func inside(spot: Vector2, size: Vector2, screen: Rect2) -> Vector2:
	return Vector2(
		clampf(spot.x, screen.position.x, maxf(screen.position.x, screen.end.x - size.x)),
		clampf(spot.y, screen.position.y, maxf(screen.position.y, screen.end.y - size.y))
	)


## Distance between two rects; 0 when they touch or overlap.
static func distance(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dy: float = maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return Vector2(dx, dy).length()


## Appends the screen rects of visible buttons under `root` to `buttons`, grown by
## BUTTON_CLEAR, skipping `own` and its children.
static func _gather(root: Node, own: Node, buttons: Array[Rect2]) -> void:
	for node: Node in root.find_children("*", "BaseButton", true, false):
		var control: Control = node as Control
		if control == own or (own != null and own.is_ancestor_of(control)):
			continue
		if not control.is_visible_in_tree():
			continue
		var rect: Rect2 = on_screen(control)
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			buttons.append(rect.grow(BUTTON_CLEAR))


## Appends the visible part of each KEEP_CLEAR control under `root` to `kept`, excluding
## what clipping parents (such as a scroll) hide.
static func _gather_kept(root: Node, kept: Array[Rect2]) -> void:
	if not root.is_inside_tree():
		return
	for node: Node in root.get_tree().get_nodes_in_group(KEEP_CLEAR):
		var control: Control = node as Control
		if root.is_ancestor_of(control) and control.is_visible_in_tree():
			var visible_rect: Rect2 = shown_rect(control)
			if visible_rect.has_area():
				kept.append(_printed(control, visible_rect))


## Screen rect of `control`, cut to what its clipping parents show.
static func shown_rect(control: Control) -> Rect2:
	var rect: Rect2 = on_screen(control)
	var parent: Control = control.get_parent_control()
	while parent != null:
		if parent.clip_contents:
			rect = rect.intersection(on_screen(parent))
		parent = parent.get_parent_control()
	return rect


## Screen-pixel rect of `control`, accounting for any canvas layer.
static func on_screen(control: Control) -> Rect2:
	var xform: Transform2D = control.get_global_transform_with_canvas()
	return Rect2(xform.origin, control.size * xform.get_scale())


## Placement cost of a slip at `rect`: overlap with `keep`, distance beyond REACH, button
## overlap, side order (`rank`) and how far the screen edge moved it (`pushed`).
static func _cost(
	rect: Rect2, keep: Rect2, buttons: Array[Rect2], rank: int, pushed: float
) -> float:
	var score: float = ON_THING * rect.intersection(keep).get_area()
	score += TOO_FAR * maxf(0.0, distance(rect, keep) - REACH)
	for box: Rect2 in buttons:
		score += ON_BUTTON * rect.intersection(box).get_area()
	return score + SIDE_STEP * rank + pushed


static func _order(first: Beside) -> Array[Beside]:
	var order: Array[Beside] = [first]
	for side: Beside in [Beside.ABOVE, Beside.BELOW, Beside.RIGHT, Beside.LEFT]:
		if not order.has(side):
			order.append(side)
	return order


## Position of a slip on `side` before sliding: aligned with `keep`'s left or top edge.
static func _aligned(side: Beside, size: Vector2, keep: Rect2, gap: float) -> Vector2:
	match side:
		Beside.ABOVE:
			return Vector2(keep.position.x, keep.position.y - gap - size.y)
		Beside.BELOW:
			return Vector2(keep.position.x, keep.end.y + gap)
		Beside.RIGHT:
			return Vector2(keep.end.x + gap, keep.position.y)
	return Vector2(keep.position.x - gap - size.x, keep.position.y)


## Candidate positions along `side`: aligned first, then slid either way in STEP increments
## while at least OVERLAP of the slip (or all of `keep`) stays level with `keep`.
static func _along(side: Beside, size: Vector2, keep: Rect2, gap: float) -> Array[Vector2]:
	var start: Vector2 = _aligned(side, size, keep, gap)
	var across: bool = side == Beside.ABOVE or side == Beside.BELOW
	var axis: Vector2 = Vector2.RIGHT if across else Vector2.DOWN
	var low: float = keep.position.x if across else keep.position.y
	var length: float = size.x if across else size.y
	var span: float = keep.size.x if across else keep.size.y
	var least: float = low - length + minf(OVERLAP, minf(length, span))
	var most: float = low + span - minf(OVERLAP, minf(length, span))
	var spots: Array[Vector2] = [start]
	var step: float = STEP
	while low - step >= least or low + step <= most:
		if low - step >= least:
			spots.append(start - axis * step)
		if low + step <= most:
			spots.append(start + axis * step)
		step += STEP
	spots.append(start + axis * (least - low))
	spots.append(start + axis * (most - low))
	return spots
