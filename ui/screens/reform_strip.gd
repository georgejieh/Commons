class_name ReformStrip
extends HFlowContainer
## Rail on the shop wall, right of the heading, that lists the Reforms in force: a labelled
## head, then one clipped slip per Reform in the order enacted. Slips that do not fit wrap onto
## further rails. Hovering or focusing a slip emits `described` so the screen's DetailSlip can
## show its rules; a newly added slip swells as it lands.

## Emitted when a slip is hovered or focused, so the screen shows that Reform's rules.
signal described(tag: Control, reform_id: String)
## Emitted when a slip is no longer hovered or focused, so the screen hides the rules.
signal left(tag: Control)

## Height of a slip's paper and of the head row, in pixels.
const TAG_HEIGHT: float = 48.0
## Padding added to a Reform's name width to get the slip width, in pixels.
const TAG_PADDING: float = 24.0
## Font size of a Reform's name on its slip at the standard text size.
const NAME_SIZE: int = 16
## Font size of the strip's heading at the standard text size.
const HEAD_SIZE: int = 16
## Gap between slips horizontally (x) and between rails vertically (y), in pixels.
const GAP: Vector2i = Vector2i(10, 4)
## Padding inside the head's label (left, top, right, bottom), keeping text 8 px from its rivets.
const PLATE: Vector4 = Vector4(24.0, 0.0, 24.0, 0.0)
## Gap between the heading and the "none yet" text, in pixels.
const HEAD_GAP: int = 14
## Distance the rail extends past its slips at each end, in pixels.
const RAIL_END: float = 6.0

## The strip's heading label.
var heading: Label = ScreenKit.eyebrow("")
## Label shown when no Reform is in force.
var none_line: Label = ScreenKit.label("", NAME_SIZE)
## The label panel behind the heading.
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
	# Uses full ink because a softer ink falls below 4.5:1 contrast on the black market plate.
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
	# The rails are drawn behind the slips, at the positions the flow laid them out.
	sort_children.connect(queue_redraw)


# Aligns the "none yet" text with the heading's baseline. Both are centred in the row but
# their fonts have different baselines, so the higher label is pushed down.
func _ready() -> void:
	var gap: float = baseline(heading) - baseline(none_line)
	var higher: Label = none_line if gap > 0.0 else heading
	var push: StyleBoxEmpty = StyleBoxEmpty.new()
	# A top margin moves centred text down by half of it.
	push.content_margin_top = absf(gap) * 2.0
	higher.add_theme_stylebox_override("normal", push)


## Baseline y of `label` when centred in a TAG_HEIGHT row with no margin.
static func baseline(label: Label) -> float:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var ascent: float = font.get_ascent(px)
	return (TAG_HEIGHT - ascent - font.get_descent(px)) / 2.0 + ascent


## Shows one slip per Reform the run holds.
func show_reforms(controller: RunController) -> void:
	_ids = controller.items.held_reforms()
	_names.clear()
	for reform_id: String in _ids:
		_names.append(controller.texts.reform_name(reform_id))
	while _tags.size() < _ids.size():
		var slip_control: Control = Control.new()
		slip_control.focus_mode = Control.FOCUS_ALL
		slip_control.mouse_filter = Control.MOUSE_FILTER_STOP
		slip_control.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		slip_control.draw.connect(_draw_tag.bind(slip_control))
		var index: int = _tags.size()
		slip_control.mouse_entered.connect(_describe.bind(index))
		slip_control.focus_entered.connect(_describe.bind(index))
		slip_control.mouse_exited.connect(func() -> void: left.emit(slip_control))
		slip_control.focus_exited.connect(func() -> void: left.emit(slip_control))
		add_child(slip_control)
		var paper_shape: Callable = func(item: RID, offset: Vector2, colour: Color) -> void:
			var paper: Rect2 = RailSlip.paper_of(Rect2(Vector2.ZERO, slip_control.size))
			RenderingServer.canvas_item_add_rect(
				item, Rect2(paper.position + offset, paper.size), colour
			)
		RoomGlow.behind(slip_control, paper_shape)
		_tags.append(slip_control)
	for index: int in _tags.size():
		var slip_control: Control = _tags[index]
		slip_control.visible = index < _ids.size()
		if slip_control.visible:
			var slip_height: float = TAG_HEIGHT + RoomKit.ROOM.slip_drop
			slip_control.custom_minimum_size = Vector2(_width(_names[index]), slip_height)
			slip_control.queue_redraw()
	none_line.visible = _ids.is_empty()


## The label panel behind the heading.
func plate() -> Control:
	return _plate


## The slip for the `index`-th enacted Reform.
func tag(index: int) -> Control:
	return _tags[index]


## Number of Reforms the strip shows, for tests.
func held_count() -> int:
	return _ids.size()


## Screen position of the centre of the next Reform's slip.
func next_center() -> Vector2:
	var count: int = _ids.size()
	if count == 0 or count > _tags.size():
		return none_line.global_position + Vector2(TAG_PADDING, TAG_HEIGHT / 2.0)
	var last: Control = _tags[count - 1]
	return last.global_position + Vector2(last.size.x + GAP.x + TAG_PADDING, last.size.y / 2.0)


## Swells the slip at `index`, as when its Reform lands on the strip.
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


## Rail rects, in `row`'s own coordinates: one behind each line of slips, as wide as the row
## plus RAIL_END at each end.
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


func _draw() -> void:
	for rail: Rect2 in ReformStrip.rail_lines(self):
		_rail.draw(get_canvas_item(), rail)


func _draw_tag(drawn: Control) -> void:
	var index: int = _tags.find(drawn)
	if index < 0 or index >= _names.size():
		return
	var wear_amount: float = BowlGrime.wear()
	var box: Rect2 = Rect2(Vector2.ZERO, drawn.size)
	var paper: Rect2 = RailSlip.hang(drawn, box, wear_amount, _ids[index].hash() & 0xFF)
	var font: Font = get_theme_default_font()
	var ink: Color = BowlGrime.faded(ScreenKit.INK, wear_amount)
	var name_px: int = TextSize.px(NAME_SIZE)
	# The name is centred in the paper below the clip's jaws.
	var text_mid_y: float = (paper.position.y + RailSlip.JAWS + paper.end.y) / 2.0
	var text_height: float = font.get_ascent(name_px) - font.get_descent(name_px)
	var text_origin: Vector2 = Vector2(TAG_PADDING / 2.0, text_mid_y + text_height / 2.0)
	drawn.draw_string(font, text_origin, _names[index], HORIZONTAL_ALIGNMENT_LEFT, -1, name_px, ink)
