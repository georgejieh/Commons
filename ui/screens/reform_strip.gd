class_name ReformStrip
extends HFlowContainer
## The rail both shops have on the wall at the right of their heading (ADR 0021, ADR 0044):
## its head on a label screwed to it, then each Reform in force a decree slip of its name
## under a bulldog clip, in the order enacted. What does
## not fit one rail hangs from a second under it, so the player can always see what they
## hold. Hovering a slip or giving it focus asks the screen's DetailSlip for its rules. A
## newly clipped one swells as it lands.

## A slip is hovered or has focus; the screen's slip should show that Reform's rules.
signal described(tag: Control, reform_id: String)
## A slip is no longer hovered or focused; the screen's slip should be put away.
signal left(tag: Control)

## The height, in pixels, of a slip's paper and of the head's row.
const TAG_HEIGHT: float = 48.0
## The room, in pixels, added to a Reform's name to make its slip's width.
const TAG_PADDING: float = 24.0
## The font size of a Reform's name on its slip, at Standard.
const NAME_SIZE: int = 16
## The font size of the strip's heading, at Standard.
const HEAD_SIZE: int = 16
## The room, in pixels, between slips across, and between one rail's slips and the next rail.
const GAP: Vector2i = Vector2i(10, 4)
## Inside the head's label, left, top, right and bottom: the words stand 8 px clear of its
## rivets.
const PLATE: Vector4 = Vector4(24.0, 0.0, 24.0, 0.0)
## Between the head and "None yet", in pixels: plainly more than a word space.
const HEAD_GAP: int = 14
## How far the rail runs past its slips at each end, in pixels.
const RAIL_END: float = 6.0

## The strip's heading.
var heading: Label = ScreenKit.eyebrow("")
## Says so when no Reform is in force.
var none_line: Label = ScreenKit.label("", NAME_SIZE)
## The label the head is on.
var _plate: PanelContainer = RoomKit.panel(RoomParts.LABEL, RoomShadow.Kind.HANGS, PLATE)
var _rail: RoomBox = RoomBox.new(RoomParts.RAIL, RoomShadow.Kind.HANGS)
var _tags: Array[Control] = []
var _ids: Array[String] = []
var _names: Array[String] = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_theme_constant_override("h_separation", GAP.x)
	add_theme_constant_override("v_separation", GAP.y)
	heading.text = tr("reform.strip").to_upper()
	heading.add_theme_font_size_override("font_size", TextSize.px(HEAD_SIZE))
	# In full ink: the black market's dark takes a softer ink under 4.5:1 on the plate.
	heading.add_theme_color_override("font_color", ScreenKit.INK)
	none_line.text = tr("reform.strip.none")
	none_line.autowrap_mode = TextServer.AUTOWRAP_OFF
	none_line.add_theme_color_override("font_color", ScreenKit.INK)
	for label: Label in [heading, none_line]:
		label.custom_minimum_size = Vector2(0, TAG_HEIGHT)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var words: HBoxContainer = ScreenKit.row([heading, none_line], HEAD_GAP)
	_plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_plate.add_child(words)
	add_child(_plate)
	# The rails are drawn behind the slips, where the flow has laid them.
	sort_children.connect(queue_redraw)


## "None yet" stands on the head's baseline. Both are centred in the row, and their faces
## set the baseline at different depths, so the higher one is pushed down to meet the other.
func _ready() -> void:
	var gap: float = baseline(heading) - baseline(none_line)
	var higher: Label = none_line if gap > 0.0 else heading
	var push: StyleBoxEmpty = StyleBoxEmpty.new()
	# A top margin moves centred text down by half of it.
	push.content_margin_top = absf(gap) * 2.0
	higher.add_theme_stylebox_override("normal", push)


## Where a label's baseline sits in the row, centred in TAG_HEIGHT with no margin.
static func baseline(label: Label) -> float:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var ascent: float = font.get_ascent(px)
	return (TAG_HEIGHT - ascent - font.get_descent(px)) / 2.0 + ascent


## Shows the Reforms the run holds, one slip each.
func show_reforms(controller: RunController) -> void:
	_ids = controller.items.held_reforms()
	_names.clear()
	for reform_id: String in _ids:
		_names.append(controller.texts.reform_name(reform_id))
	while _tags.size() < _ids.size():
		var shown: Control = Control.new()
		shown.focus_mode = Control.FOCUS_ALL
		shown.mouse_filter = Control.MOUSE_FILTER_STOP
		shown.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		shown.draw.connect(_draw_tag.bind(shown))
		var index: int = _tags.size()
		shown.mouse_entered.connect(_describe.bind(index))
		shown.focus_entered.connect(_describe.bind(index))
		shown.mouse_exited.connect(func() -> void: left.emit(shown))
		shown.focus_exited.connect(func() -> void: left.emit(shown))
		add_child(shown)
		var paper_shape: Callable = func(to: RID, offset: Vector2, strength: Color) -> void:
			var paper: Rect2 = RailSlip.paper_of(Rect2(Vector2.ZERO, shown.size))
			RenderingServer.canvas_item_add_rect(
				to, Rect2(paper.position + offset, paper.size), strength
			)
		RoomGlow.behind(shown, paper_shape)
		_tags.append(shown)
	for index: int in _tags.size():
		var shown: Control = _tags[index]
		shown.visible = index < _ids.size()
		if shown.visible:
			var tall: float = TAG_HEIGHT + RoomKit.ROOM.slip_drop
			shown.custom_minimum_size = Vector2(_width(_names[index]), tall)
			shown.queue_redraw()
	none_line.visible = _ids.is_empty()


## The plate the strip's head is on, at the start of its first line.
func plate() -> Control:
	return _plate


## The slip for the Reform enacted index-th, for tests and the pinning.
func tag(index: int) -> Control:
	return _tags[index]


## How many Reforms the strip shows; for tests and the playtest.
func held_count() -> int:
	return _ids.size()


## Where the next Reform's slip will be pinned, its middle on screen.
func next_center() -> Vector2:
	var count: int = _ids.size()
	if count == 0 or count > _tags.size():
		return none_line.global_position + Vector2(TAG_PADDING, TAG_HEIGHT / 2.0)
	var last: Control = _tags[count - 1]
	return last.global_position + Vector2(last.size.x + GAP.x + TAG_PADDING, last.size.y / 2.0)


## Swells a pinned slip, as when its Reform lands on the strip.
func pulse(index: int) -> void:
	if index >= 0 and index < _tags.size():
		_tags[index].pivot_offset = _tags[index].size / 2.0
		UiMotion.pulse(_tags[index])


func _describe(index: int) -> void:
	if index < _ids.size():
		described.emit(_tags[index], _ids[index])


func _width(text: String) -> float:
	var font: Font = get_theme_default_font()
	var name_px: int = TextSize.px(NAME_SIZE)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px).x + TAG_PADDING


## Where the rails behind a flow of slips are drawn, in the flow's own space: one behind
## each line the flow has laid, over the whole of its width and RAIL_END past each end.
static func rail_lines(row: Control) -> Array[Rect2]:
	var tops: Array[float] = []
	for child: Node in row.get_children():
		var piece: Control = child as Control
		if piece != null and piece.visible and not tops.has(piece.position.y):
			tops.append(piece.position.y)
	var lines: Array[Rect2] = []
	for top: float in tops:
		lines.append(Rect2(-RAIL_END, top, row.size.x + RAIL_END * 2.0, RoomKit.ROOM.rail_height))
	return lines


## A rail behind each row of slips, over the whole of the strip.
func _draw() -> void:
	for rail: Rect2 in ReformStrip.rail_lines(self):
		_rail.draw(get_canvas_item(), rail)


func _draw_tag(drawn: Control) -> void:
	var index: int = _tags.find(drawn)
	if index < 0 or index >= _names.size():
		return
	var worn: float = BowlGrime.wear()
	var box: Rect2 = Rect2(Vector2.ZERO, drawn.size)
	var paper: Rect2 = RailSlip.hang(drawn, box, worn, _ids[index].hash() & 0xFF)
	var font: Font = get_theme_default_font()
	var ink: Color = BowlGrime.faded(ScreenKit.INK, worn)
	var name_px: int = TextSize.px(NAME_SIZE)
	# Under the clip's jaws, the name stands in the middle of the paper they leave.
	var middle: float = (paper.position.y + RailSlip.JAWS + paper.end.y) / 2.0
	var line: float = font.get_ascent(name_px) - font.get_descent(name_px)
	var at: Vector2 = Vector2(TAG_PADDING / 2.0, middle + line / 2.0)
	drawn.draw_string(font, at, _names[index], HORIZONTAL_ALIGNMENT_LEFT, -1, name_px, ink)
