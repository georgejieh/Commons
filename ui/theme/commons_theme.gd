class_name CommonsTheme
extends RefCounted
## Builds the game's component theme from UiStyle tokens: ticket buttons in four kinds,
## a gold focus ring (the red ticket's focus is the plates' light instead), paper sheets,
## meters, form controls and a type scale. Screens pick a kind with theme_type_variation;
## nothing styles itself by hand. Its font sizes come from TextSize, so the app builds it
## again when the text size changes.

## The UI style tokens: the inks, papers and sizes the theme is built from.
const STYLE: UiStyle = preload("res://data/ui/ui_style.tres")
## The body font, and the face of captions and the tracked eyebrows.
const MEDIUM: FontVariation = preload("res://ui/theme/oswald_medium.tres")
## The heavy face of headlines, titles and button labels.
const BOLD: FontVariation = preload("res://ui/theme/oswald_bold.tres")
## The card stock a sheet is made of, and every ticket is cut from.
const PANEL_PAPER: Texture2D = preload("res://art/ui/panel_paper.png")
## The type variation of the main button, a red ticket.
const PRIMARY: String = "PrimaryButton"
## The type variation of the plain button, a kraft ticket; also what Button is.
const SECONDARY: String = "Button"
## The type variation of a button in the coupon's green ticket.
const COUPON: String = "CouponButton"
## The type variation of a ticket left undyed, with ink text.
const GHOST: String = "GhostButton"
## The type variation of a Label for a screen's big heading, in vermilion.
const HEADLINE: String = "Headline"
## The type variation of a Label for a sheet's title, in ink.
const TITLE: String = "Title"
## The type variation of the small tracked line above a heading.
const EYEBROW: String = "Eyebrow"
## The type variation of a Label for small print under something.
const CAPTION: String = "Caption"
## The type variation of a PanelContainer that is a paper sheet.
const SHEET: String = "Sheet"
## The card stock's border, in texture pixels, that a sheet never stretches.
const SHEET_BORDER: float = 26.0
## How much a hovered ticket's ink lightens.
const HOVER_LIGHTEN: float = 0.12
## How much a pressed ticket's ink darkens.
const PRESS_DARKEN: float = 0.15
## A ticket is the sheet's card stock at this scale, so its ruled border stays clear of
## a small button's label.
const TICKET_SCALE: float = 0.4
## The pixel size of the drawn slider knob.
const KNOB: int = 26
## The pixel size of the drawn check box.
const BOX: int = 26
## How far a disabled ticket fades.
const DISABLED_ALPHA: float = 0.45
## The meta a focus look that is a light, not a ring, carries.
const LIGHT_META: StringName = &"focus_light"

static var _stock: ImageTexture = null


## The theme for the text size chosen now; build it again when the text size changes.
static func build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font = MEDIUM
	theme.default_font_size = TextSize.px(STYLE.body_size)
	_buttons(theme)
	_labels(theme)
	_sheet(theme)
	_controls(theme)
	return theme


## Each kind of button is a ticket of the card stock dyed in its own ink.
static func _buttons(theme: Theme) -> void:
	_button(theme, SECONDARY, STYLE.ticket_kraft, STYLE.paper_bright)
	_button(theme, PRIMARY, STYLE.ticket_red, STYLE.paper_bright)
	_button(theme, COUPON, STYLE.ticket_green, STYLE.paper_bright)
	_button(theme, GHOST, Color.WHITE, STYLE.ink)


## One kind of button: its tickets for every state, dyed ink, with text in text.
static func _button(theme: Theme, name: String, ink: Color, text: Color) -> void:
	if name != SECONDARY:
		theme.set_type_variation(name, "Button")
	theme.set_stylebox("normal", name, _ticket(ink))
	theme.set_stylebox("hover", name, _ticket(ink.lightened(HOVER_LIGHTEN)))
	theme.set_stylebox("pressed", name, _ticket(ink.darkened(PRESS_DARKEN)))
	theme.set_stylebox("hover_pressed", name, _ticket(ink.darkened(PRESS_DARKEN)))
	theme.set_stylebox("disabled", name, _ticket(Color(ink, DISABLED_ALPHA)))
	var focus: StyleBox = _focus_ring(STYLE.plate_radius)
	if name == PRIMARY:
		focus = focus_light(true)
	theme.set_stylebox("focus", name, focus)
	theme.set_font("font", name, BOLD)
	theme.set_font_size("font_size", name, TextSize.px(STYLE.button_size))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		theme.set_color(state, name, text)
	theme.set_color("font_hover_pressed_color", name, text)
	theme.set_color("font_focus_color", name, text)
	theme.set_color("font_disabled_color", name, Color(text, DISABLED_ALPHA + 0.2))


## A printed ticket: the panels' own card stock with its ruled border, its corners as round
## as the desk plate's (TicketStock), dyed with the kind's ink. Every state keeps the label
## in the same place, in the ticket's middle: a press darkens the stock and the button's own
## scale gives (UiMotion.hoverable), since a label that sank in a ticket that stayed put
## read as a button gone off centre.
static func _ticket(ink: Color) -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = _ticket_stock()
	box.set_texture_margin_all(SHEET_BORDER * TICKET_SCALE)
	box.modulate_color = ink
	box.content_margin_left = STYLE.pad_x
	box.content_margin_right = STYLE.pad_x
	box.content_margin_top = STYLE.pad_y
	box.content_margin_bottom = STYLE.pad_y
	return box


## A gold ring round a control at the focus gap, its corners round about the control's own
## corner radius, so it follows a round face.
static func _focus_ring(corner: int = STYLE.radius) -> StyleBoxFlat:
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = STYLE.gold
	ring.set_border_width_all(STYLE.focus_width)
	ring.set_corner_radius_all(corner + STYLE.focus_gap)
	ring.set_expand_margin_all(STYLE.focus_gap)
	return ring


## The focus look of a red ticket (ADR 0046): no ring but the plates' light, a soft falloff
## in the ticket's own rounded shape from full strength at its edge to nothing at the
## glow's reach (StoreRoom.glow_reach), in the paper's amber on paper
## (StoreRoom.glow_paper_color, 2.5 to 1 against it) or the desk's gold on a dark ground.
## One draw: StyleBoxFlat's shadow with no centre and no border.
static func focus_light(on_paper: bool) -> StyleBoxFlat:
	var room: StoreRoom = RoomKit.ROOM
	var light: StyleBoxFlat = StyleBoxFlat.new()
	light.draw_center = false
	light.set_border_width_all(0)
	light.set_corner_radius_all(STYLE.plate_radius)
	light.shadow_color = room.glow_paper_color if on_paper else room.glow_color
	light.shadow_size = roundi(room.glow_reach)
	light.anti_aliasing = true
	light.set_meta(LIGHT_META, true)
	return light


## True for a focus look that is a light (focus_light), which is the one light on its
## control: the arrival draws none of its own round it.
static func is_light(box: StyleBox) -> bool:
	return box != null and box.has_meta(LIGHT_META)


static func _labels(theme: Theme) -> void:
	theme.set_color("font_color", "Label", STYLE.ink)
	_level(theme, HEADLINE, BOLD, STYLE.headline_size, STYLE.vermilion)
	_level(theme, TITLE, BOLD, STYLE.title_size, STYLE.ink)
	_level(theme, EYEBROW, tracked(), STYLE.eyebrow_size, STYLE.ink_soft)
	_level(theme, CAPTION, MEDIUM, STYLE.caption_size, STYLE.ink_soft)


## One level of the type scale, as a label variation.
static func _level(theme: Theme, name: String, font: Font, base: int, color: Color) -> void:
	theme.set_type_variation(name, "Label")
	theme.set_font("font", name, font)
	theme.set_font_size("font_size", name, TextSize.px(base))
	theme.set_color("font_color", name, color)


## The medium face with wide letter spacing, for small uppercase labels.
static func tracked() -> FontVariation:
	var made: FontVariation = MEDIUM.duplicate()
	made.spacing_glyph = STYLE.eyebrow_tracking
	return made


static func _sheet(theme: Theme) -> void:
	theme.set_type_variation(SHEET, "PanelContainer")
	var paper: StyleBoxTexture = StyleBoxTexture.new()
	paper.texture = PaperCut.sheet(PANEL_PAPER)
	paper.set_texture_margin_all(SHEET_BORDER)
	paper.set_content_margin_all(STYLE.gap + 6)
	theme.set_stylebox("panel", SHEET, paper)
	theme.set_stylebox("panel", "TooltipPanel", paper)
	theme.set_color("font_color", "TooltipLabel", STYLE.ink)


static func _controls(theme: Theme) -> void:
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(STYLE.ink, 0.6)
	track.border_color = STYLE.ink
	track.set_border_width_all(1)
	track.set_corner_radius_all(STYLE.radius)
	theme.set_stylebox("background", "ProgressBar", track)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = STYLE.gold
	fill.set_corner_radius_all(STYLE.radius)
	theme.set_stylebox("fill", "ProgressBar", fill)
	var rail: StyleBoxFlat = track.duplicate()
	rail.content_margin_top = 4
	rail.content_margin_bottom = 4
	theme.set_stylebox("slider", "HSlider", rail)
	var grabbed: StyleBoxFlat = fill.duplicate()
	grabbed.bg_color = STYLE.vermilion
	theme.set_stylebox("grabber_area", "HSlider", grabbed)
	theme.set_stylebox("grabber_area_highlight", "HSlider", grabbed)
	var knob: ImageTexture = _seal(STYLE.vermilion)
	theme.set_icon("grabber", "HSlider", knob)
	theme.set_icon("grabber_highlight", "HSlider", _seal(STYLE.vermilion.lightened(0.15)))
	theme.set_icon("grabber_disabled", "HSlider", _seal(STYLE.ink_soft))
	theme.set_icon("unchecked", "CheckBox", _check_box(false))
	theme.set_icon("checked", "CheckBox", _check_box(true))
	# A choice of one in a group (the text size) is the same box.
	theme.set_icon("radio_unchecked", "CheckBox", _check_box(false))
	theme.set_icon("radio_checked", "CheckBox", _check_box(true))
	theme.set_constant("h_separation", "CheckBox", 12)
	theme.set_stylebox("focus", "HSlider", _focus_ring())
	theme.set_stylebox("focus", "CheckBox", _focus_ring())
	# CheckBox inherits Button's look; it reads as a plain line of text with a box.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var plain: StyleBoxEmpty = StyleBoxEmpty.new()
		plain.content_margin_top = 4
		plain.content_margin_bottom = 4
		theme.set_stylebox(state, "CheckBox", plain)
	theme.set_color("font_focus_color", "CheckBox", STYLE.ink)
	theme.set_color("font_hover_pressed_color", "CheckBox", STYLE.vermilion)
	theme.set_font("font", "CheckBox", MEDIUM)
	theme.set_color("font_color", "CheckBox", STYLE.ink)
	theme.set_color("font_hover_color", "CheckBox", STYLE.vermilion)
	theme.set_color("font_pressed_color", "CheckBox", STYLE.ink)
	theme.set_font_size("font_size", "CheckBox", TextSize.px(STYLE.body_size + 4))
	var field: StyleBoxFlat = StyleBoxFlat.new()
	field.bg_color = STYLE.paper_bright
	field.border_color = STYLE.ink
	field.set_border_width_all(STYLE.border)
	field.set_corner_radius_all(STYLE.radius)
	field.set_content_margin_all(8)
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("focus", "LineEdit", _focus_ring())
	theme.set_color("font_color", "LineEdit", STYLE.ink)


## A round ink seal with a paper rim, for the slider's knob.
static func _seal(ink: Color) -> ImageTexture:
	var image: Image = Image.create_empty(KNOB, KNOB, false, Image.FORMAT_RGBA8)
	var middle: Vector2 = Vector2(KNOB, KNOB) / 2.0
	for y: int in KNOB:
		for x: int in KNOB:
			var far: float = (Vector2(x + 0.5, y + 0.5) - middle).length()
			var color: Color = Color(0, 0, 0, 0)
			if far < KNOB / 2.0 - 4.0:
				color = ink
			elif far < KNOB / 2.0 - 2.0:
				color = STYLE.paper_bright
			elif far < KNOB / 2.0:
				color = STYLE.ink
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## An inked box on paper; checked, it is filled with a vermilion stamp.
static func _check_box(checked: bool) -> ImageTexture:
	var image: Image = Image.create_empty(BOX, BOX, false, Image.FORMAT_RGBA8)
	for y: int in BOX:
		for x: int in BOX:
			var edge: int = mini(mini(x, y), mini(BOX - 1 - x, BOX - 1 - y))
			var color: Color = STYLE.paper_bright
			if edge < 3:
				color = STYLE.ink
			elif checked and edge >= 6:
				color = STYLE.vermilion
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## The sheet's card stock scaled down and cut round for buttons, made once.
static func _ticket_stock() -> ImageTexture:
	if _stock == null:
		_stock = TicketStock.cut(PANEL_PAPER, TICKET_SCALE, STYLE.plate_radius)
	return _stock
