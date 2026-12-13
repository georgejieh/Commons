class_name DetailSlip
extends PanelContainer
## Shared slip that explains whatever a shop's compact pieces point at: the item's name over its
## rules, with each keyword's meaning, on aged paper. It shows while a piece is hovered or has
## focus, placed beside the piece by SlipPlacer (above or below first), never over the piece
## or its button and kept on screen. It stays closed while `quiet` says so, as during the
## arrival. For a piece in a row at the screen's foot (SlipPlacer.LOW_ROW) it is wide and low.

## Gap between the slip and the piece it explains, in pixels.
const GAP: float = 10.0
## Least space kept between the slip and the screen's edge, in pixels.
const MARGIN: float = 16.0
## Same for a low slip, which needs the height.
const LOW_MARGIN: float = 8.0
## Padding inside the paper's printed border, which ends 17 px in, matching the keyword slip.
const PADDING: int = KeywordSlip.PADDING
## Width of the text on a low slip at standard text size, in pixels. It grows with the text
## size, making the slip longer rather than taller as far as the space beside its piece allows.
## At 1000 the longest rule on a counter has its meanings on one line.
const LOW_WIDTH: float = 1000.0
## Meta key marking a piece whose leaving the tree already hides the slip.
const WATCHED: StringName = &"detail_slip_watched"

## Returns true while the slip must stay closed; unset, it never must.
var quiet: Callable = Callable()
## The part of the screen whose buttons the slip keeps clear of, such as a sheet over the page
## whose own buttons are the only ones showing. The slip also keeps clear of that part's text
## beyond the row of the piece it explains. Unset, it keeps clear of the whole screen's buttons.
var within: Node = null
var _anchor: Control = null
var _above: bool = true
var _rule: String = ""
## The row at the screen's foot that the piece is in, or null.
var _row: Node = null


func _init() -> void:
	add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = ScreenKit.LAYER_SLIP
	visible = false
	resized.connect(_place)


## Explains `piece` with `title` over `rule`, above it if `above` is true, otherwise below.
func show_for(piece: Control, title: String, rule: String, above: bool = true) -> void:
	if quiet.is_valid() and bool(quiet.call()):
		hide_slip()
		return
	_anchor = piece
	_above = above
	_rule = rule
	ScreenKit.clear(self)
	_row = _low_row(piece)
	var text_width: float = Keywords.slip_width()
	if _row != null:
		var room_beside: float = SlipPlacer.on_screen(piece).position.x - GAP - LOW_MARGIN
		text_width = clampf(room_beside - PADDING * 2.0, text_width, LOW_WIDTH * TextSize.factor())
	var content: Control = Keywords.slip(rule, title, text_width)
	add_child(content)
	# The slip only explains, so clicks go through it to whatever is under it.
	for node: Node in [content] + content.find_children("*", "Control", true, false):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not piece.has_meta(WATCHED):
		piece.set_meta(WATCHED, true)
		piece.tree_exiting.connect(hide_for.bind(piece))
	visible = true
	reset_size()
	_place()


## Explains a piece with `title` over `rule` while `control` is hovered or has focus. The piece
## is `control` itself, or `piece` when given, such as the paper a Buy button stands for, which
## the slip then keeps clear of whole.
func follow(control: Control, title: String, rule: String, piece: Control = null) -> void:
	var explained: Control = control if piece == null else piece
	control.mouse_entered.connect(show_for.bind(explained, title, rule))
	control.focus_entered.connect(show_for.bind(explained, title, rule))
	control.mouse_exited.connect(hide_for.bind(explained))
	control.focus_exited.connect(hide_for.bind(explained))


## Hides the slip if it is explaining `piece`.
func hide_for(piece: Control) -> void:
	if _anchor == piece:
		hide_slip()


## Hides the slip and forgets the piece it explained.
func hide_slip() -> void:
	_anchor = null
	_rule = ""
	visible = false


## The piece the slip explains now, for tests.
func anchor() -> Control:
	return _anchor


## The row at the screen's foot that the slip may lie over, or null, for the walks' layout
## audit.
func row() -> Node:
	return _row


## The rule text the slip shows now, or "" while hidden, for tests.
func shown_rule() -> String:
	return _rule if visible else ""


## Returns the row at the screen's foot that `piece` is in, or null.
static func _low_row(piece: Control) -> Node:
	var node: Node = piece
	while node != null and not node.is_in_group(SlipPlacer.LOW_ROW):
		node = node.get_parent()
	return node


func _place() -> void:
	if _anchor == null or not is_instance_valid(_anchor) or not _anchor.is_inside_tree():
		return
	var screen: Rect2 = get_viewport_rect().grow(-(MARGIN if _row == null else LOW_MARGIN))
	var anchor_rect: Rect2 = SlipPlacer.on_screen(_anchor)
	var placement: SlipPlacer.Beside = (
		SlipPlacer.Beside.ABOVE if _above else SlipPlacer.Beside.BELOW
	)
	var root: Node = within if within != null else get_tree().root
	var other_texts: Array[Rect2] = []
	if within != null:
		other_texts = SlipPlacer.texts_beyond(_anchor.get_parent(), root, self)
	global_position = SlipPlacer.place(
		size, anchor_rect, GAP, screen, root, self, placement, other_texts
	)
