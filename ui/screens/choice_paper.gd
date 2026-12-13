class_name ChoicePaper
extends Control
## One item of an open envelope as a readable paper: a Directive as a typed document with each
## Rate it raises, a Campaign as its leaflet, or a plot card as its face. A caption strip below
## shows what a card's mark does, or why the item cannot be kept. The item is the button: a
## click, or accept while focused, keeps it. When pointed at, it lifts under a gilt frame
## (GiltFrame) and a Keep tag, and asks the envelope's screen to explain it.

## Hovered or focused: the screen should explain this item.
signal pointed(index: int)
## Sent with the item's index when it is kept, by a click or by accept while it has the focus.
signal kept(index: int)

## Scene a plot card's face is made from, the same one the table draws.
const CARD_SCENE: PackedScene = preload("res://ui/cards/card_view.tscn")
## Item size with up to three choices. It is slightly wider than a Campaign leaflet, the widest
## item, so a leaflet, a card and a document all fill the full height and line up.
const ITEM_FEW: Vector2 = Vector2(270, 340)
## Item size with four or more choices.
const ITEM_MANY: Vector2 = Vector2(238, 300)
## Most choices that still get the larger size, ITEM_FEW.
const FEW: int = 3
## Height of the caption strip under the item, in pixels.
const CAPTION_HEIGHT: float = 92.0
## Gap between the item and its caption strip, in pixels.
const GAP: float = 8.0
## Space above the item for it to lift into with its tag, so a pointed paper stays inside its
## own box.
const LIFT_ROOM: float = 40.0
## Distance a pointed item lifts, in pixels.
const LIFT: float = 12.0
## Scale a pointed item grows to.
const LIFT_SCALE: float = 1.04
## Seconds a pointed item takes to lift or settle.
const LIFT_TIME: float = 0.16
## Distance of the gilt frame from the item, in pixels.
const FRAME_OFF: float = 5.0
## Reach of the gilt frame's halo, in pixels.
const HALO_REACH: float = 10.0
## Side margins of the Keep tag, in pixels.
const TAG_MARGIN: int = 12
## Size of a Directive's name at full size and standard text, before shrinking to one line.
const NAME_SIZE: int = 26
## Size of a Directive's Rate lines, never under 16 px.
const LINE_SIZE: int = 16
## Size of the caption under the item at standard text.
const CAPTION_SIZE: int = 17
## Padding of the caption strip's paper, in pixels.
const CAPTION_PADDING: int = 20
## Padding of a Directive document, clear of the paper's printed border (17 px).
const DOCUMENT_PADDING: int = 20
## Width the document's padding and border take from its name's width, in pixels.
const DOCUMENT_INSET: float = 44.0
## Smallest size a Directive's name shrinks to when keeping one line, at standard text.
const DOCUMENT_NAME_LEAST: int = 18
## Ink of a refusal caption: dark red.
const REFUSED_INK: Color = Color("7a160d")

## Position of the item among the envelope's choices, from 0, sent with pointed and kept.
var index: int = -1
## The item's own button: invisible, the size of the item, drawn over it.
var keep: Button = Button.new()
## Lift progress: 0 at rest, 1 fully lifted under the pointer.
var lift: float = 0.0:
	set(value):
		lift = value
		_lifted.position = Vector2(0, LIFT_ROOM - LIFT * value)
		_lifted.scale = Vector2.ONE * (1.0 + (LIFT_SCALE - 1.0) * value)
		queue_redraw()
## The item's name, shown in the screen's explanation.
var title: String = ""
## The item's full rules, for the slip that explains it.
var rule: String = ""
## A Directive's Rate lines, ticked when it is issued; empty for any other item.
var lines: Array[Label] = []
## The item drawn: a document, a leaflet or a card, for the seal and for tests.
var item: Control = null
## Size of the item's place, set by setup().
var item_size: Vector2 = ITEM_FEW

var _caption: Label = ScreenKit.label("", CAPTION_SIZE)
var _strip: PanelContainer = PanelContainer.new()
var _holder: Control = Control.new()
var _place: CenterContainer = CenterContainer.new()
## Parent of the parts that lift: the item's place and its Keep tag.
var _lifted: Control = Control.new()
var _tag: Label = Label.new()
var _lifting: Tween = null
var _cursor: bool = false
var _takeable: bool = true


## Returns the item size for an envelope showing `count` items.
static func item_for(count: int) -> Vector2:
	return ITEM_FEW if count <= FEW else ITEM_MANY


## True when a paper in `shelf`'s open envelope needs a caption strip, because a card's mark
## needs explaining or an item cannot be kept. Then every paper keeps space for a strip.
static func needs_strips(shelf: EnvelopeShelf) -> bool:
	for place: int in shelf.count():
		var kind: int = shelf.kind(place)
		var is_plain: bool = (
			kind == EnvelopeShelf.KIND_DIRECTIVE or kind == EnvelopeShelf.KIND_CAMPAIGN
		)
		if not is_plain or not shelf.refusal_key(place).is_empty():
			return true
	return false


## Returns the whole paper's size for an item of size `place`: lift space, the item and, if
## `strips`, its caption strip.
static func size_for(place: Vector2, strips: bool = true) -> Vector2:
	var strip_height: float = GAP + CAPTION_HEIGHT if strips else 0.0
	return Vector2(place.x, LIFT_ROOM + place.y + strip_height)


## Lays the paper out as item `item_index` of size `place`. With `strips`, keeps space under
## the item for a caption. Call before showing an item.
func setup(item_index: int, place: Vector2, strips: bool = true) -> void:
	index = item_index
	item_size = place
	var paper_size: Vector2 = size_for(place, strips)
	custom_minimum_size = paper_size
	size = paper_size
	pivot_offset = paper_size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lifted.size = place
	_lifted.pivot_offset = place / 2.0
	_lifted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lifted)
	_place.custom_minimum_size = place
	_place.size = place
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lifted.add_child(_place)
	# Always in the tree so it is freed with the paper; visible only where there is space.
	var strip: Control = _caption_strip(place.x)
	strip.position = Vector2(0, LIFT_ROOM + place.y + GAP)
	strip.size = Vector2(place.x, CAPTION_HEIGHT)
	strip.visible = strips
	add_child(strip)
	_make_tag()
	# The item is the button: it has no visible style, only pointer and focus handling.
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		keep.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	keep.position = Vector2(0, LIFT_ROOM)
	keep.size = place
	keep.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(keep)
	lift = 0.0
	keep.mouse_entered.connect(func() -> void: pointed.emit(index))
	keep.focus_entered.connect(func() -> void: pointed.emit(index))
	keep.pressed.connect(func() -> void: kept.emit(index))


## Creates the Keep tag that hangs on a pointed item's top edge.
func _make_tag() -> void:
	_tag.text = tr("envelope.keep").to_upper()
	_tag.theme_type_variation = CommonsTheme.EYEBROW
	_tag.add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = ScreenKit.RED
	ground.set_corner_radius_all(ScreenKit.STYLE.radius)
	ground.content_margin_left = TAG_MARGIN
	ground.content_margin_right = TAG_MARGIN
	_tag.add_theme_stylebox_override("normal", ground)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.visible = false
	_lifted.add_child(_tag)


## Shows a Directive as a typed document: its name over one Rate line per hand type it raises,
## filling the item's place like a leaflet or card, with text from the top.
func show_directive(controller: RunController, directive_id: String) -> void:
	title = controller.texts.directive_name(directive_id)
	rule = controller.texts.directive_text(directive_id)
	var sheet: VBoxContainer = ScreenKit.card(item_size)
	sheet.add_theme_constant_override("separation", 2)
	sheet.alignment = BoxContainer.ALIGNMENT_BEGIN
	sheet.add_child(ScreenKit.eyebrow(tr(DirectiveSheet.EYEBROW)))
	var name_label: Label = ScreenKit.label(title, NAME_SIZE)
	name_label.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_fit_one_line(name_label, item_size.x - DOCUMENT_INSET)
	sheet.add_child(name_label)
	sheet.add_child(HSeparator.new())
	for hand_type: int in controller.items.directive_types(directive_id):
		var line: Label = ScreenKit.label(
			DirectiveSheet.rate_line(controller, hand_type), LINE_SIZE
		)
		# The condensed face keeps each Rate line to two lines at 16 px in the small place.
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.add_theme_constant_override("line_spacing", -2)
		sheet.add_child(line)
		lines.append(line)
	item = ScreenKit.card_panel(sheet)
	item.add_theme_stylebox_override("panel", ScreenKit.paper_style(DOCUMENT_PADDING))
	item.custom_minimum_size = item_size
	item.clip_contents = true
	_place.add_child(item)
	# Measured after it is in the tree, where the theme applies, so sizes match what is drawn.
	_fit_lines(sheet, name_label)


## Fits the document to its fixed place. The Rate lines grow with the text size only while the
## whole document fits. If the lines at standard size still do not fit, the name shrinks down
## to its standard-text size.
func _fit_lines(sheet: VBoxContainer, name_label: Label) -> void:
	var content_width: float = item_size.x - DOCUMENT_PADDING * 2.0
	var content_height: float = item_size.y - DOCUMENT_PADDING * 2.0
	var fits: Callable = func(font_size: int) -> bool:
		for line: Label in lines:
			line.add_theme_font_size_override("font_size", font_size)
		return ColumnMeasure.height(sheet, content_width) <= content_height
	var line_px: int = TextSize.fit(LINE_SIZE, LINE_SIZE, fits)
	fits.call(line_px)
	var font: Font = name_label.get_theme_font("font")
	var name_width: float = item_size.x - DOCUMENT_INSET
	var least: int = NameFit.one_line_size(
		font, name_label.text, name_width, NAME_SIZE, TextSize.least(DOCUMENT_NAME_LEAST)
	)
	var name_px: int = name_label.get_theme_font_size("font_size")
	while name_px > least and ColumnMeasure.height(sheet, content_width) > content_height:
		name_px -= 1
		name_label.add_theme_font_size_override("font_size", maxi(name_px, TextSize.least(least)))


## Sets a Directive's name on one line at a size between NAME_SIZE and DOCUMENT_NAME_LEAST if
## one fits in `width`. A longer name wraps between words at the least size.
func _fit_one_line(name_label: Label, width: float) -> void:
	var font: Font = name_label.get_theme_font("font")
	var least: int = TextSize.least(DOCUMENT_NAME_LEAST)
	var font_size: int = NameFit.one_line_size(font, title, width, TextSize.px(NAME_SIZE), least)
	NameFit.apply(name_label, title, width, font_size, TextSize.least(NameFit.LEAST))


## Shows a Campaign as its leaflet, as large as the place allows.
func show_campaign(controller: RunController, campaign_id: String) -> void:
	title = controller.texts.campaign_name(campaign_id)
	rule = controller.texts.campaign_text(campaign_id)
	var leaflet: CampaignLeaflet = CampaignLeaflet.new()
	leaflet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leaflet.show_campaign(
		index, campaign_id, title, "", controller.items.is_private_campaign(campaign_id)
	)
	_set_item(leaflet, CampaignLeaflet.SIZE)


## Shows a plot card: its real face with its chop or rosette, and a caption saying what the
## mark does.
func show_card(controller: RunController, kind: int, card: CardInstance) -> void:
	title = controller.texts.envelope_card_text(kind, "name", card)
	rule = controller.texts.envelope_card_text(kind, "text", card)
	var view: CardView = CARD_SCENE.instantiate()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_item(view, view.custom_minimum_size)
	view.bind(card)
	view.visible = true
	# Binding resets the view's scale and pivot, so set them again.
	view.pivot_offset = Vector2.ZERO
	view.scale = Vector2.ONE * _fit_scale(view.custom_minimum_size)
	_say(controller.texts.envelope_card_text(kind, "caption", card), ScreenKit.INK)


## Sets whether the item can be kept. When `can_keep` is false, Keep is disabled and the strip
## shows `why` in dark red. The item stays at full strength either way.
func set_takeable(can_keep: bool, why: String) -> void:
	_takeable = can_keep
	keep.disabled = not can_keep
	if not can_keep:
		_holder.visible = true
		_say(why, REFUSED_INK)


## True while the item can be kept; false when a caption says why not.
func is_takeable() -> bool:
	return _takeable


## The caption text under the item, for tests.
func caption() -> String:
	return _caption.text


## The caption's label, for tests.
func caption_label() -> Label:
	return _caption


## The paper strip the caption is printed on, for tests.
func caption_strip() -> PanelContainer:
	return _strip


## Sets whether the mouse, keyboard or gamepad points at this item. A pointed item lifts under
## a gilt frame and its Keep tag; one that cannot be kept stays down under a plain dark frame.
## With reduced motion nothing moves and only the frame and tag show.
func set_cursor(is_on: bool) -> void:
	if is_on == _cursor:
		return
	_cursor = is_on
	if is_on:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_tag.visible = is_on and _takeable
	if _tag.visible:
		_tag.reset_size()
		_tag.position = Vector2((item_size.x - _tag.size.x) / 2.0, -_tag.size.y / 2.0)
	var target_lift: float = 1.0 if is_on and _takeable else 0.0
	if _lifting != null and _lifting.is_valid():
		_lifting.kill()
	if UiMotion.reduced() or not is_inside_tree():
		lift = 0.0
	else:
		_lifting = create_tween()
		_lifting.set_trans(Tween.TRANS_BACK if is_on else Tween.TRANS_CUBIC)
		_lifting.set_ease(Tween.EASE_OUT)
		_lifting.tween_property(self, "lift", target_lift, LIFT_TIME)
	queue_redraw()


## True while this paper is the one pointed at.
func is_pointed() -> bool:
	return _cursor


## True while the Keep tag shows on a pointed item that can be kept, for tests.
func shows_keep_tag() -> bool:
	return _tag.visible


## Returns the strip of paper under the item that the caption is printed on, hidden while the
## caption is empty.
func _caption_strip(strip_width: float) -> Control:
	_holder.custom_minimum_size = Vector2(strip_width, CAPTION_HEIGHT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_theme_stylebox_override("panel", ScreenKit.paper_style(CAPTION_PADDING))
	_strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.visible = false
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	_caption.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_caption)
	_holder.add_child(_strip)
	return _holder


func _say(text: String, ink: Color) -> void:
	_caption.text = text
	_caption.add_theme_color_override("font_color", ink)
	_strip.visible = not text.is_empty()


## Scales `new_item` to fit the item's place, keeping its shape. A holder of the scaled size is
## centred in the place.
func _set_item(new_item: Control, base: Vector2) -> void:
	item = new_item
	var scale_by: float = _fit_scale(base)
	var holder: Control = Control.new()
	holder.custom_minimum_size = (base * scale_by).floor()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place.add_child(holder)
	holder.add_child(new_item)
	# Scale from the corner so the item fills its holder exactly.
	new_item.pivot_offset = Vector2.ZERO
	new_item.scale = Vector2.ONE * scale_by


## Returns the scale that fits a piece of size `base` into the item's place, keeping its shape.
func _fit_scale(base: Vector2) -> float:
	return minf(item_size.x / base.x, item_size.y / base.y)


func _draw() -> void:
	if not _cursor:
		return
	var grown: Vector2 = item_size * _lifted.scale
	var origin: Vector2 = _lifted.position + (item_size - grown) / 2.0
	var frame: PackedVector2Array = GiltFrame.path(Rect2(origin, grown).grow(FRAME_OFF))
	if not _takeable:
		draw_polyline(frame, REFUSED_INK, 2.0, true)
		return
	GiltFrame.halo(self, frame, HALO_REACH, 0.09)
	GiltFrame.gild(self, frame, 1.0, index)
