class_name DetailSlip
extends PanelContainer
## One shared slip that explains whatever a shop's compact pieces point at (ADR 0021):
## the item's name over its rules with each keyword's meaning, as the Keywords.slip
## tooltip has it, on aged paper. It shows while a piece is hovered or holds focus, and
## stands right beside that piece, above or below it first, as SlipPlacer places every
## slip: never over the piece or its button, kept on screen. While quiet says so,
## as it does through the arrival, whose slip is the only explanation on screen, it
## stays closed. For a piece in a row at the screen's foot (SlipPlacer.LOW_ROW) it is wide
## and low, so it stands in that row.

## The gap between the slip and the piece it explains, in pixels.
const GAP: float = 10.0
## The least room kept between the slip and the screen's edge, in pixels.
const MARGIN: float = 16.0
## The same for a low slip, which needs the height.
const LOW_MARGIN: float = 8.0
## Inside the paper's printed border, which ends 17 px in, as the keyword slip has it.
const PADDING: int = KeywordSlip.PADDING
## The width of what is written on a low slip at Standard, in pixels: it grows with the
## text, so a larger size makes the slip longer and not taller, as far as the room beside
## its piece allows. At 1000 the longest rule on a counter, Unplanned Economy's, has its
## meanings on one line at Standard.
const LOW_WIDTH: float = 1000.0
## Marks a piece whose leaving the tree already hides the slip.
const WATCHED: StringName = &"detail_slip_watched"

## Returns true while the slip must stay closed; unset, it never must.
var quiet: Callable = Callable()
## The part of the screen whose buttons the slip keeps off: a sheet over the page, whose
## own buttons are the only ones that show, and whose text beyond the row of the piece it
## explains the slip keeps off too; unset, the whole screen's buttons.
var within: Node = null
var _anchor: Control = null
var _above: bool = true
var _rule: String = ""
## The row at the screen's foot the piece stands in, or null.
var _row: Node = null


func _init() -> void:
	add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = ScreenKit.LAYER_SLIP
	visible = false
	resized.connect(_place)


## Explains piece: title over rule, above it or below it.
func show_for(piece: Control, title: String, rule: String, above: bool = true) -> void:
	if quiet.is_valid() and bool(quiet.call()):
		hide_slip()
		return
	_anchor = piece
	_above = above
	_rule = rule
	ScreenKit.clear(self)
	_row = _low_row(piece)
	var wide: float = Keywords.SLIP_WIDTH
	if _row != null:
		var beside: float = SlipPlacer.on_screen(piece).position.x - GAP - LOW_MARGIN
		wide = clampf(beside - PADDING * 2.0, Keywords.SLIP_WIDTH, LOW_WIDTH * TextSize.factor())
	var content: Control = Keywords.slip(rule, title, wide)
	add_child(content)
	# It only explains: a click goes through it to whatever lies under.
	for node: Node in [content] + content.find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not piece.has_meta(WATCHED):
		piece.set_meta(WATCHED, true)
		piece.tree_exiting.connect(hide_for.bind(piece))
	visible = true
	reset_size()
	_place()


## Explains piece, title over rule, while control is hovered or holds the focus. The piece
## is the control itself, or the paper a Buy button on it stands for, which the slip then
## keeps off whole.
func follow(control: Control, title: String, rule: String, piece: Control = null) -> void:
	var explained: Control = control if piece == null else piece
	control.mouse_entered.connect(show_for.bind(explained, title, rule))
	control.focus_entered.connect(show_for.bind(explained, title, rule))
	control.mouse_exited.connect(hide_for.bind(explained))
	control.focus_exited.connect(hide_for.bind(explained))


## Hides the slip if it is explaining piece.
func hide_for(piece: Control) -> void:
	if _anchor == piece:
		hide_slip()


## Puts the slip away and forgets the piece it explained.
func hide_slip() -> void:
	_anchor = null
	_rule = ""
	visible = false


## The piece the slip explains now, for tests.
func anchor() -> Control:
	return _anchor


## The row at the screen's foot the slip stands in, which it may lie over, or null, for
## the walks' layout audit.
func row() -> Node:
	return _row


## The rules the slip shows now, or "" while it is hidden, for tests.
func shown_rule() -> String:
	return _rule if visible else ""


## The row at the screen's foot that piece stands in, or null.
static func _low_row(piece: Control) -> Node:
	var node: Node = piece
	while node != null and not node.is_in_group(SlipPlacer.LOW_ROW):
		node = node.get_parent()
	return node


func _place() -> void:
	if _anchor == null or not is_instance_valid(_anchor) or not _anchor.is_inside_tree():
		return
	var screen: Rect2 = get_viewport_rect().grow(-(MARGIN if _row == null else LOW_MARGIN))
	var around: Rect2 = SlipPlacer.on_screen(_anchor)
	var side: SlipPlacer.Beside = SlipPlacer.Beside.ABOVE if _above else SlipPlacer.Beside.BELOW
	var root: Node = within if within != null else get_tree().root
	var others: Array[Rect2] = []
	if within != null:
		others = SlipPlacer.texts_beyond(_anchor.get_parent(), root, self)
	global_position = SlipPlacer.place(size, around, GAP, screen, root, self, side, others)
