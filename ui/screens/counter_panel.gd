class_name CounterPanel
extends PanelContainer
## One offer on a shop's counter: a small sheet of village paper holding a Campaign's leaflet
## in a wire stand, or a Reform's decree on an easel under a clip, or a sealed envelope leaning
## on one. It shows the item's kind, name and price tag. The full rules appear in the screen's
## DetailSlip, which the panel asks for while hovered or while its tag has focus. All panels
## on the counter share one size and one name font size, the smallest any name needs.

## Hovered or focused: the slip should explain this panel.
signal described(panel: CounterPanel)
## Sent when neither hover nor focus holds the panel any more, so the slip may stop.
signal left(panel: CounterPanel)

## How a panel is drawn, by what it offers: a Campaign's leaflet, a Reform's decree or an
## envelope.
enum Look { LEAFLET, DECREE, ENVELOPE }

## Size of every panel on the counter, in pixels.
const SIZE: Vector2 = Vector2(195, 144)
## Size of the name before it shrinks to fit, at standard text.
const NAME_SIZE: int = 21
## Smallest size a name shrinks to on one line, before it wraps between words.
const LEAST_NAME: int = 16
## Width of the name: the panel less its side margins.
const NAME_WIDTH: float = 171.0
## Size of the Buy ticket's text at standard text.
const BUY_SIZE: int = 18
## Size of the kind eyebrow at standard text.
const KIND_SIZE: int = 13
## Distance a stand extends past its paper: left, top, right, bottom.
const STAND: Vector4 = Vector4(5.0, -34.0, 5.0, 5.0)
## Distance an easel extends past its paper: left, top, right, bottom.
const EASEL: Vector4 = Vector4(6.0, 4.0, 14.0, 5.0)
## Fraction of a stand's height, at its foot, drawn in front of the paper (its front rails).
const STAND_LIP: float = 0.47
## Fraction of an easel's height, at its foot, drawn in front of the paper (the ledge and feet).
const EASEL_LIP: float = 0.25
## Height in pixels of the part of the holder drawn in front of the paper, below the tag.
const LIP: float = 38.0
## Distance the paper on an easel ends above the panel's foot, behind the ledge, in pixels.
const ON_LEDGE: float = 18.0
## Clear space under the tag for the holder, in pixels.
const FOOT: int = 30
## Group every panel on the counter belongs to, so they share one name size and width.
const ROW: StringName = &"counter_panels"
## Distance down the paper where the jaws of an easel's clip sit, in pixels.
const JAWS: float = 13.0

## The panel's price tag.
var buy: Button = RoomKit.tag_button(RoomKit.ROOM.small_tag_inset)
## The item's ID, for the slip.
var item_id: String = ""
## The item's name, for the slip.
var title: String = ""
## The item's full rules, for the slip.
var rule: String = ""

var _look: Look = Look.LEAFLET
var _private: bool = false
## An envelope's wrapping.
var _wrapping: EnvelopeDef.Wrapping = EnvelopeDef.Wrapping.STRING_TIE
var _which: int = 0
var _kind: Label = Label.new()
var _name: Label = Label.new()
var _sold: Label = Label.new()
## Size the name would use on its own, before the row shares one.
var _own_size: int = 0
var _column: VBoxContainer = VBoxContainer.new()
## The paper's outline as last drawn, in the panel's pixels.
var _body: PackedVector2Array = []


func _init() -> void:
	custom_minimum_size = SIZE
	add_to_group(ROW)
	# Fill vertically so every paper on the counter is as tall as the tallest and starts at the
	# same top.
	size_flags_vertical = Control.SIZE_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margins: StyleBoxEmpty = StyleBoxEmpty.new()
	margins.content_margin_left = 10
	margins.content_margin_right = 10
	margins.content_margin_top = 22
	margins.content_margin_bottom = FOOT
	add_theme_stylebox_override("panel", margins)
	var column: VBoxContainer = _column
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	_kind.theme_type_variation = CommonsTheme.EYEBROW
	_kind.add_theme_font_size_override("font_size", TextSize.px(KIND_SIZE))
	_name.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_name.add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE))
	_name.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	_sold.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_sold.add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE + 4))
	_sold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sold.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for label: Label in [_kind, _name, _sold]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		column.add_child(label)
	_name.clip_text = false
	buy.add_theme_font_size_override("font_size", TextSize.px(BUY_SIZE))
	column.add_child(buy)
	add_child(column)
	mouse_entered.connect(func() -> void: described.emit(self))
	mouse_exited.connect(func() -> void: left.emit(self))
	buy.mouse_entered.connect(func() -> void: described.emit(self))
	buy.focus_entered.connect(func() -> void: described.emit(self))
	buy.focus_exited.connect(func() -> void: left.emit(self))


## Shows an item for sale: its kind, name and rules, and a Buy button reading `price`.
func offer(
	appearance: Look, kind: String, id: String, name_text: String, rule_text: String, price: String
) -> void:
	_look = appearance
	item_id = id
	title = name_text
	rule = rule_text
	_which = id.hash() & 0xFF
	_kind.text = kind.to_upper()
	_fit_name(name_text)
	buy.text = price
	_kind.visible = true
	_name.visible = true
	buy.visible = true
	_sold.visible = false
	_ink()
	queue_redraw()


## Shows a sold place: the paper with `word` on it and no button.
func sold(appearance: Look, word: String) -> void:
	_look = appearance
	item_id = ""
	title = ""
	rule = ""
	_sold.text = word
	_kind.visible = false
	_name.visible = false
	buy.visible = false
	_sold.visible = true
	_ink()
	queue_redraw()


## Sets how an envelope is wrapped; it matters only for an envelope's panel.
func set_wrapping(chosen: EnvelopeDef.Wrapping) -> void:
	_wrapping = chosen
	queue_redraw()


## Returns how an envelope is wrapped.
func wrapping() -> EnvelopeDef.Wrapping:
	return _wrapping


## Sets whether this is a private Campaign, whose leaflet has a black band like the tray's.
func set_private(is_on: bool) -> void:
	_private = is_on
	queue_redraw()


## True for a private Campaign's leaflet, whose band is black.
func is_private() -> bool:
	return _private


## Returns how the panel is drawn, by the kind of offer it holds.
func look() -> Look:
	return _look


## The name label, for tests.
func name_label() -> Label:
	return _name


## Sets the name on one line, shrinking to LEAST_NAME, then wrapping between words.
func _fit_name(name_text: String) -> void:
	var least: int = TextSize.least(LEAST_NAME)
	var font_size: int = NameFit.one_line_size(
		ScreenKit.DISPLAY_BOLD, name_text, NAME_WIDTH, TextSize.px(NAME_SIZE), least
	)
	_own_size = font_size
	NameFit.apply(_name, name_text, NAME_WIDTH, font_size, TextSize.least(LEAST_NAME))
	_share_row.call_deferred()


## Gives every panel on the counter the smallest name size any of them needs, and the width of
## the widest, counting its price tag's text.
func _share_row() -> void:
	if not is_inside_tree():
		return
	var row: Array[CounterPanel] = []
	for node: Node in get_tree().get_nodes_in_group(ROW):
		var panel: CounterPanel = node as CounterPanel
		if panel != null and panel.is_visible_in_tree():
			row.append(panel)
	var least: int = TextSize.px(NAME_SIZE)
	for panel: CounterPanel in row:
		if panel._name.visible and panel._own_size > 0:
			least = mini(least, panel._own_size)
	var panel_width: float = SIZE.x
	for panel: CounterPanel in row:
		if panel._name.visible:
			var floor_size: int = TextSize.least(LEAST_NAME)
			NameFit.apply(panel._name, panel._name.text, NAME_WIDTH, least, floor_size)
		var margin_width: float = panel.get_theme_stylebox("panel").get_minimum_size().x
		panel_width = maxf(
			panel_width, ceilf(panel._column.get_combined_minimum_size().x + margin_width)
		)
	for panel: CounterPanel in row:
		panel.custom_minimum_size = Vector2(panel_width, SIZE.y)


## Returns the box of the paper's outline as last drawn, in screen coordinates, for tests.
func painted() -> Rect2:
	var box: Rect2 = Rect2()
	for index: int in _body.size():
		var point: Rect2 = Rect2(get_global_transform() * _body[index], Vector2.ZERO)
		box = point if index == 0 else box.merge(point)
	return box


## The name the label shows, for tests.
func shown_name() -> String:
	return _name.text


## Sets dark ink with a paper halo, readable over any grime at any stage.
func _ink() -> void:
	var halo: Color = RoomKit.paper()
	for label: Label in [_kind, _name, _sold]:
		label.add_theme_color_override("font_color", ScreenKit.INK)
		label.add_theme_color_override("font_outline_color", halo)
		label.add_theme_constant_override("outline_size", CampaignLeaflet.HALO)
	_sold.add_theme_color_override("font_color", ScreenKit.RED)


func _draw() -> void:
	var grime: float = BowlGrime.wear()
	var sheet: Rect2 = Rect2(Vector2.ZERO, size)
	var on_easel: bool = _look != Look.LEAFLET
	var holder_part: String = RoomParts.EASEL if on_easel else RoomParts.STAND
	var reach: Vector4 = EASEL if on_easel else STAND
	var holder_rect: Rect2 = sheet.grow_individual(reach.x, reach.y, reach.z, reach.w)
	RoomShadow.draw(get_canvas_item(), holder_rect, RoomShadow.Kind.STANDS)
	draw_texture_rect(RoomKit.art(holder_part), holder_rect, false)
	var ledge_cut: float = ON_LEDGE if on_easel else 0.0
	_paper(sheet.grow_individual(0.0, 0.0, 0.0, -ledge_cut), grime)
	_lip(RoomKit.art(holder_part), holder_rect, EASEL_LIP if on_easel else STAND_LIP)
	if _look == Look.DECREE:
		var clip_top: Vector2 = Vector2(sheet.get_center().x, JAWS)
		RailSlip.clip(get_canvas_item(), clip_top, RoomKit.ROOM.clip_height)


func _paper(sheet: Rect2, grime: float) -> void:
	if _look == Look.DECREE:
		_body = DecreePaper.poster(self, sheet, grime, _which)
	elif _look == Look.ENVELOPE:
		_body = EnvelopePaper.draw(self, sheet, _wrapping, grime, _which)
	else:
		_body = CampaignPaper.leaflet(self, sheet, _private, grime, _which, RoomKit.paper())


## Draws the bottom `share` of the holder's art over the paper's foot, LIP tall.
func _lip(holder_art: Texture2D, holder_rect: Rect2, share: float) -> void:
	var extent: Vector2 = holder_art.get_size()
	var source_region: Rect2 = Rect2(0.0, extent.y * (1.0 - share), extent.x, extent.y * share)
	draw_texture_rect_region(
		holder_art,
		Rect2(holder_rect.position.x, holder_rect.end.y - LIP, holder_rect.size.x, LIP),
		source_region
	)
