class_name CampaignLeaflet
extends TipHost
## One held Campaign drawn as an aged paper leaflet: its kind on a printed band and its name
## in dark type. Hover shows its rule. A leaflet that cannot be used now shows a red line at the
## foot and its tip says why. An armed leaflet lifts and gets a gold edge; the keyboard or
## gamepad cursor gives it a focus ring.

## Sent with the leaflet's place when it is clicked or accepted, so the tray can arm it.
signal chosen(slot: int)

## Size of a full-size leaflet, in pixels.
const SIZE: Vector2 = Vector2(118, 150)
## Scale of a compact leaflet, for a shop's shelf, which has less height.
const COMPACT: float = 0.8
## Name size at full size and standard text, before shrinking to fit.
const NAME_SIZE: int = 19
## Smallest name size at full size, so it stays readable at 1080p.
const LEAST_NAME: int = 16
## Smallest name size on a compact leaflet, so its longest word fits.
const LEAST_COMPACT_NAME: int = 13
## Side margin of the name at full size, in pixels.
const SIDE: float = 6.0
## Side margin of the name on a compact leaflet, in pixels.
const SIDE_COMPACT: float = 4.0
## Size of the kind text on the printed band at standard text.
const KIND_SIZE: int = 12
## Least space on each side of the kind text, in pixels, as set on a compact leaflet at
## standard text. At larger text sizes the text shrinks before it gets closer to the edge.
const KIND_CLEAR: float = 7.0
## Space above and below the text column, in pixels: above (x) and below (y) at full size,
## above (z) and below (w) when compact.
const ENDS: Vector4 = Vector4(18.0, 10.0, 14.0, 10.0)
## Space between the column's lines, in pixels.
const LINE_GAP: int = 4
## Size of the red status line at the foot, the smallest readable size.
const STATUS_SIZE: int = 16
## Width of the paper-coloured halo round the text, so stains never cross a letter.
const HALO: int = 4
## Height an armed leaflet lifts, in pixels; the tray keeps this much space clear above it.
const LIFT: float = 14.0
## Width of the ring round an armed or cursored leaflet, which extends this far outside it.
const RING: float = 3.0

## Tracked font for the kind text, made once so the text can be measured.
static var _kind_face: Font = null

## Tray place the leaflet holds, from 0, or -1 before it is set up.
var slot: int = -1
## Id of the Campaign shown, or empty while the place is bare.
var campaign_id: String = ""
## Refusal reason it cannot be used now, or 0 when it can.
var reason: int = 0
## True while this is the leaflet armed for Use; its edge turns gold.
var armed: bool = false
## True while the keyboard or gamepad cursor is on it; it draws the focus ring.
var cursor: bool = false

## Red label saying why the leaflet cannot be used now.
var status: Label = Label.new()
## True on a page built as a room, whose paper the leaflet is printed on.
var in_room: bool = false
var _private: bool = false
var _eyebrow: Label = Label.new()
var _name: Label = Label.new()
var _compact: bool = false


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var margins: StyleBoxEmpty = StyleBoxEmpty.new()
	margins.content_margin_left = SIDE
	margins.content_margin_right = SIDE
	margins.content_margin_top = ENDS.x
	margins.content_margin_bottom = ENDS.y
	add_theme_stylebox_override("panel", margins)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", LINE_GAP)
	_eyebrow.theme_type_variation = CommonsTheme.EYEBROW
	_eyebrow.add_theme_font_size_override("font_size", TextSize.px(KIND_SIZE))
	_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_name.add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE))
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Fixed width so the wrapped name never makes the leaflet grow.
	_name.custom_minimum_size = Vector2(SIZE.x - SIDE * 2.0, 0)
	status.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	status.add_theme_font_size_override("font_size", TextSize.px(STATUS_SIZE))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.text = tr("campaign.not_now")
	status.visible = false
	for label: Label in [_eyebrow, _name, status]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_constant_override("outline_size", HALO)
		column.add_child(label)
	add_child(column)


## Shows the Campaign `held_id` in tray place `at_slot` with its `title`, `rule` and kind. Use
## set_reason() to mark it unusable.
func show_campaign(
	at_slot: int, held_id: String, title: String, rule: String, private: bool
) -> void:
	slot = at_slot
	campaign_id = held_id
	_private = private
	_eyebrow.text = tr("campaign.eyebrow.private" if private else "campaign.eyebrow.collective")
	_eyebrow.text = _eyebrow.text.to_upper()
	_fit_kind()
	_fit_name(title)
	var paper: Color = _ground()
	for label: Label in [_eyebrow, _name, status]:
		label.add_theme_color_override("font_color", ScreenKit.INK)
		label.add_theme_color_override("font_outline_color", paper)
	status.add_theme_color_override("font_color", ScreenKit.WARNING_RED)
	set_tip(title, rule)
	queue_redraw()


## Marks the leaflet with refusal reason `refusal`, explained by `why` in the tip, or clears
## the mark when `refusal` is 0. The leaflet keeps full strength either way.
func set_reason(refusal: int, why: String) -> void:
	reason = refusal
	status.visible = refusal != 0
	var rule: String = tip_rule()
	var base: String = rule.split("\n\n")[0]
	set_tip(_name.text, base if refusal == 0 else "%s\n\n%s" % [base, why])


## Switches between full and compact size, with matching type.
func set_compact(is_on: bool) -> void:
	var extent: Vector2 = leaf_size(is_on)
	custom_minimum_size = extent
	# The cached minimum size is stale until refreshed, and size never goes below it.
	update_minimum_size()
	size = extent
	pivot_offset = extent / 2.0
	_compact = is_on
	_name.custom_minimum_size = Vector2(extent.x - (SIDE_COMPACT if is_on else SIDE) * 2.0, 0)
	var margins: StyleBoxEmpty = get_theme_stylebox("panel") as StyleBoxEmpty
	if margins != null:
		margins.content_margin_top = ENDS.z if is_on else ENDS.x
		margins.content_margin_bottom = ENDS.w if is_on else ENDS.y
		margins.content_margin_left = SIDE_COMPACT if is_on else SIDE
		margins.content_margin_right = SIDE_COMPACT if is_on else SIDE
	_fit_kind()
	_fit_name(_name.text)
	queue_redraw()


## Sets the name at its size, shrinking only as far as the longest word needs, so lines break
## only between words.
func _fit_name(title: String) -> void:
	var base: int = maxi(roundi(NAME_SIZE * (COMPACT if _compact else 1.0)), LEAST_NAME)
	var least: int = LEAST_COMPACT_NAME if _compact else LEAST_NAME
	var name_width: float = _name.custom_minimum_size.x
	NameFit.apply(_name, title, name_width, TextSize.px(base), TextSize.least(least))


## The tracked font for the kind text.
static func _kind() -> Font:
	if _kind_face == null:
		_kind_face = CommonsTheme.tracked()
	return _kind_face


## Sizes the kind text to the text-size setting, never below standard, while keeping KIND_CLEAR
## from each edge.
func _fit_kind() -> void:
	var kind_font: Font = _kind()
	var max_width: float = custom_minimum_size.x - KIND_CLEAR * 2.0
	var fits: Callable = func(px: int) -> bool:
		return (
			kind_font.get_string_size(_eyebrow.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			<= max_width
		)
	_eyebrow.add_theme_font_size_override("font_size", TextSize.fit(KIND_SIZE, KIND_SIZE, fits))


## The kind label on the band, for tests.
func kind_label() -> Label:
	return _eyebrow


## The name label, for tests.
func name_label() -> Label:
	return _name


## Returns the leaflet size: full, or full scaled by COMPACT and rounded.
static func leaf_size(compact: bool) -> Vector2:
	return (SIZE * COMPACT).round() if compact else SIZE


## Sets whether the leaflet is armed and redraws its edge; the tray calls it.
func set_armed(is_on: bool) -> void:
	armed = is_on
	queue_redraw()


## Sets whether the cursor is on the leaflet and redraws its ring; the tray and keyboard call it.
func set_cursor(is_on: bool) -> void:
	cursor = is_on
	queue_redraw()


## True while the red status line is shown.
func says_not_now() -> bool:
	return status.visible


## True for a private Campaign, whose band is drawn black, for tests.
func is_private() -> bool:
	return _private


## The name the label shows, for tests.
func shown_name() -> String:
	return _name.text


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		chosen.emit(slot)
		accept_event()


## The paper the leaflet is printed on: the village's, or the room's.
func _ground() -> Color:
	return RoomKit.paper() if in_room else CampaignPaper.paper(BowlGrime.wear())


func _draw() -> void:
	var grime: float = BowlGrime.wear()
	var sheet: Rect2 = Rect2(Vector2.ZERO, size)
	CampaignPaper.leaflet(self, sheet, _private, grime, slot + 1, _ground())
	if armed or cursor:
		var edge: Color = CampaignPaper.ink(ScreenKit.HINT, grime * 0.5)
		draw_rect(Rect2(Vector2.ZERO, size).grow(RING), edge, false, RING)
