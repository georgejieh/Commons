class_name ScreenKit
extends RefCounted
## Builders for the pieces most screens share: pages over art or paper, headers, labels,
## buttons by kind, paper sheets and the colour constants. Screens call `reveal()` to animate
## their pieces in.

## Art library for backdrops, paper and pictures.
const ART: ArtLibrary = preload("res://data/ui/art.tres")
## Design tokens that the colours, gaps and sizes below come from.
const STYLE: UiStyle = preload("res://data/ui/ui_style.tres")
## Bold display font for titles; everything else uses the theme's medium weight.
const DISPLAY_BOLD: FontVariation = preload("res://ui/theme/oswald_bold.tres")
## Height of the display font's capitals as a fraction of its size.
const CAPITALS: float = 0.82
## Height of the display font's lowercase letters (such as x, o) as a fraction of its size.
const SMALLS: float = 0.58
## Typewriter font for ledger figures.
const TYPEWRITER: FontFile = preload("res://art/fonts/CourierPrime-Regular.ttf")
## Bold typewriter font for ledger titles and bold lines.
const TYPEWRITER_BOLD: FontFile = preload("res://art/fonts/CourierPrime-Bold.ttf")
## Card stock colour for panels and cards. The colours below are shared by every screen;
## each is defined once in the style data.
const PAPER: Color = STYLE.paper
## Black of print and outlines.
const INK: Color = STYLE.ink
## Red for signals: stamps, refusals, the main action.
const RED: Color = STYLE.vermilion
## Dark red for warning text printed on paper.
const WARNING_RED: Color = STYLE.warning_red
## Gold for highlighting the important item.
const GOLD: Color = STYLE.gold
## Green for coupons and what pays them, on paper.
const COUPON: Color = STYLE.coupon
## Lighter green for coupons over the dark table.
const COUPON_ON_DARK: Color = STYLE.coupon_on_dark
## Deep red of a seal's ink: a landlord's mark, a caught lie, a total.
const SEAL: Color = STYLE.seal
## Faded ink for a loss counted on the table.
const LOSS: Color = STYLE.loss
## Muted brown for what is settled or waiting, such as a cleared audit.
const QUIET: Color = STYLE.quiet
## Near-black printed on tickets, chips and the surname slip.
const TICKET_INK: Color = STYLE.ticket_ink
## Red of a picked ticket and of a printed band.
const PICKED: Color = STYLE.picked
## Brass ring around a focused ticket or paper.
const FOCUS_RING: Color = STYLE.focus_ring
## Worn brown of a ticket's band, a locked ticket and a perforation.
const WORN_PRINT: Color = STYLE.worn_print
## Dark brown edge around village paper.
const PAPER_EDGE: Color = STYLE.paper_edge
## Faint brown of a printed frame, a ledger's band and a keyword's secondary text.
const FAINT_INK: Color = STYLE.faint_ink
## Brown line of a fold across paper.
const FOLD: Color = STYLE.fold
## Gold of a hint: a hinted card's edge and a usable Campaign's mark.
const HINT: Color = STYLE.hint
## Cream card stock a playing card is printed on.
const CARD_STOCK: Color = STYLE.card_stock
## Bright red printed on a wild card's ribbon and on a file's stamp.
const PRINT_RED: Color = STYLE.print_red
## Red of an ending's title and frame.
const ENDING_INK: Color = STYLE.ending_ink
## Older, darker paper of a portrait's mount and wall notices.
const OLD_PAPER: Color = STYLE.old_paper
## Wheat ochre fill of the Quota bar and the Famine meter.
const GRAIN_BAR: Color = STYLE.grain_bar
## Empty background of the table's top bar and the Quota bar.
const BAR_GROUND: Color = STYLE.bar_ground
## Warm gold of a met Quota's bar and of a callout's rays.
const GLOW: Color = STYLE.glow
## Layer z_index values, lowest first. This one lifts a piece being animated over its row.
const LAYER_LIFTED: int = 1
## Layer for a seal, a flying paper and the rank picker's question; over every piece.
const LAYER_OVER: int = 2
## Layer for the shop's slip, which explains the pieces under it.
const LAYER_SLIP: int = 3
## Layer for an opened envelope, which covers the page and the slip.
const LAYER_ENVELOPE: int = 4
## Layer for the deck sheet (over the envelope whose deck card it places) and for a card
## dragged on the swap board.
const LAYER_SHEET: int = 5
## Dim over the backdrop under the content, so text on art stays readable.
const SHADE: Color = Color(0.08, 0.06, 0.04, 0.3)
## Darker dim under a verdict or summary centred on one sheet.
const VERDICT_SHADE: Color = Color(0.05, 0.03, 0.02, 0.55)
## Width in pixels of the paper halo around text on art.
const HALO_SIZE: int = 10
## Page margin in pixels.
const PAGE_MARGIN: int = 88
## Meta key where a page stores its fit callable, so `clear_page` can disconnect it.
const PAGE_FIT: StringName = &"page_fit"
## Minimum button width in pixels, so a short label still makes a full ticket.
const MIN_BUTTON_WIDTH: int = 260


## Full-screen page over `backdrop` (or paper if null) holding a column. The backdrop is
## tinted by `tint` and darkened by `dim`; returns the column.
static func page(
	root: Control, backdrop: Texture2D = null, dim: Color = SHADE, tint: Color = Color.WHITE
) -> VBoxContainer:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var art: TextureRect = cover(backdrop if backdrop != null else ART.paper)
	art.modulate = tint
	root.add_child(art)
	if backdrop != null:
		root.theme = _halo_theme()
		root.add_child(shade(dim))
	var margin: MarginContainer = margins(PAGE_MARGIN, PAGE_MARGIN)
	root.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", STYLE.gap + 8)
	margin.add_child(column)
	var make_room: Callable = PageFit.give_way.bind(root, margin, column)
	root.resized.connect(make_room)
	root.set_meta(PAGE_FIT, make_room)
	column.minimum_size_changed.connect(make_room)
	return column


## Frees every child of `node`, removing them from the tree at once so new children lay
## out without them.
static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Clears a page built on `root`, disconnecting its fit, so the page can be built again.
static func clear_page(root: Control) -> void:
	if root.has_meta(PAGE_FIT):
		var page_fit: Callable = root.get_meta(PAGE_FIT)
		if root.resized.is_connected(page_fit):
			root.resized.disconnect(page_fit)
		root.remove_meta(PAGE_FIT)
	clear(root)


## Full-screen page over `backdrop` with its content centred on one sheet, for verdicts and
## summaries.
static func centered_sheet(root: Control, backdrop: Texture2D) -> VBoxContainer:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cover(backdrop))
	root.add_child(shade(VERDICT_SHADE))
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var sheet: VBoxContainer = card(Vector2(1040, 0))
	sheet.add_theme_constant_override("separation", STYLE.gap + 10)
	center.add_child(card_panel(sheet))
	return sheet


## Full-screen page over `backdrop` with its content on one sheet down the left side. A
## sheet taller than the page is scaled down so its last button stays on screen.
static func side_sheet(root: Control, backdrop: Texture2D, width: float) -> VBoxContainer:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cover(backdrop))
	root.add_child(shade(SHADE))
	var sheet: VBoxContainer = card(Vector2(width, 0))
	sheet.add_theme_constant_override("separation", STYLE.gap + 8)
	var panel: Control = card_panel(sheet)
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = PAGE_MARGIN
	panel.offset_top = PAGE_MARGIN / 2.0
	panel.offset_bottom = -PAGE_MARGIN / 2.0
	panel.offset_right = PAGE_MARGIN + width
	var fit_sheet: Callable = _fit_side_sheet.bind(root, panel)
	panel.minimum_size_changed.connect(fit_sheet)
	panel.resized.connect(fit_sheet)
	root.resized.connect(fit_sheet)
	root.set_meta(PAGE_FIT, fit_sheet)
	return sheet


## Scales a side sheet down from its top-left corner when it is taller than the page.
static func _fit_side_sheet(root: Control, panel: Control) -> void:
	var available_height: float = root.size.y - PAGE_MARGIN
	var content_height: float = panel.get_combined_minimum_size().y
	var factor: float = (
		1.0
		if content_height <= available_height or available_height <= 0.0
		else available_height / content_height
	)
	panel.pivot_offset = Vector2.ZERO
	panel.scale = Vector2(factor, factor)


## Returns true, and marks the event handled, if `event` is a Cancel press (Escape or
## gamepad B) while `shown_page` is visible. Pages with a Back button use it.
static func take_cancel(shown_page: Control, event: InputEvent) -> bool:
	if not shown_page.is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return false
	shown_page.get_viewport().set_input_as_handled()
	return true


## Header with a small eyebrow label over a large headline.
static func header(eyebrow_text: String, headline_text: String, color: Color = RED) -> Control:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	block.add_child(eyebrow(eyebrow_text))
	var headline: Label = styled(headline_text, CommonsTheme.HEADLINE)
	headline.add_theme_color_override("font_color", color)
	block.add_child(headline)
	return block


## One-line uppercase label in the eyebrow type level, for the line above a heading.
static func eyebrow(text: String) -> Label:
	return styled(text.to_upper(), CommonsTheme.EYEBROW)


## Label in the theme type level `level`.
static func styled(text: String, level: String) -> Label:
	var new_label: Label = Label.new()
	new_label.text = text
	new_label.theme_type_variation = level
	# Headlines and eyebrows stay on one line; a wrapping label in a row shrinks to nothing.
	var one_line: bool = level == CommonsTheme.HEADLINE or level == CommonsTheme.EYEBROW
	new_label.autowrap_mode = (
		TextServer.AUTOWRAP_OFF if one_line else TextServer.AUTOWRAP_WORD_SMART
	)
	return new_label


## Label with `font_size` (given at the standard size), scaled to the chosen text size.
static func label(text: String, font_size: int, color: Color = INK) -> Label:
	var new_label: Label = Label.new()
	new_label.text = text
	if font_size >= STYLE.title_size:
		new_label.add_theme_font_override("font", DISPLAY_BOLD)
	new_label.add_theme_font_size_override("font_size", TextSize.px(font_size))
	new_label.add_theme_color_override("font_color", color)
	new_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return new_label


## Button of kind `kind` (CommonsTheme.PRIMARY, SECONDARY, COUPON or GHOST) that lifts on
## hover and sinks when pressed.
static func button(text: String, kind: String = CommonsTheme.SECONDARY) -> Button:
	var new_button: Button = Button.new()
	new_button.text = text
	new_button.theme_type_variation = kind
	new_button.custom_minimum_size = Vector2(MIN_BUTTON_WIDTH, 0)
	new_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UiMotion.hoverable(new_button)
	return new_button


## Horizontal row of `children`, spaced by `separation`.
static func row(children: Array[Control], separation: int = STYLE.gap) -> HBoxContainer:
	var new_row: HBoxContainer = HBoxContainer.new()
	new_row.add_theme_constant_override("separation", separation)
	for child: Control in children:
		new_row.add_child(child)
	return new_row


## Theme giving labels a paper-coloured halo so ink text reads over busy art.
static func _halo_theme() -> Theme:
	var theme: Theme = Theme.new()
	for type: String in ["Label", CommonsTheme.EYEBROW, CommonsTheme.HEADLINE]:
		theme.set_constant("outline_size", type, HALO_SIZE)
		theme.set_color("font_outline_color", type, PAPER)
	return theme


## Theme that removes the text halo, for text on a paper sheet. Set it as the sheet's theme.
static func ink_theme() -> Theme:
	var theme: Theme = Theme.new()
	for type: String in ["Label", CommonsTheme.EYEBROW, CommonsTheme.HEADLINE, CommonsTheme.TITLE]:
		theme.set_constant("outline_size", type, 0)
	return theme


## Full-rect colour overlay for a page's backdrop; it ignores input.
static func shade(color: Color) -> ColorRect:
	var overlay: ColorRect = ColorRect.new()
	overlay.color = color
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return overlay


## Margin container filling a page: `side` pixels left and right, `top` pixels above and below.
static func margins(side: int, top: int) -> MarginContainer:
	var container: MarginContainer = MarginContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right"]:
		container.add_theme_constant_override("margin_" + edge, side)
	for edge: String in ["top", "bottom"]:
		container.add_theme_constant_override("margin_" + edge, top)
	return container


## Texture that fills its parent, cropped to keep its aspect ratio.
static func cover(texture: Texture2D) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = ArtStages.resolve(texture)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Aged card stock style with its ink border at the edges, for hand-drawn panels.
static func paper_style(margin: int = 18) -> StyleBoxTexture:
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = PaperCut.sheet(ArtStages.resolve(ART.panel_paper))
	style.set_texture_margin_all(CommonsTheme.SHEET_BORDER)
	style.set_content_margin_all(margin)
	return style


## Paper sheet of at least `min_size` holding a column; returns the column.
static func card(min_size: Vector2) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = CommonsTheme.SHEET
	panel.custom_minimum_size = min_size
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	return column


## The outer panel of a card column, for adding it to a row.
static func card_panel(column: VBoxContainer) -> Control:
	return column.get_parent() as Control


## Animates the pieces of `column` in one after another.
static func reveal(column: Container) -> void:
	var pieces: Array[Control] = []
	for child: Node in column.get_children():
		var piece: Control = child as Control
		if piece != null:
			pieces.append(piece)
	UiMotion.enter(pieces)


## Stretches `points` horizontally so the outermost points lie on `rect`'s left and right
## sides. Corners stay irregular, but every paper drawn for one box is as wide as the box.
static func across(points: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var min_x: float = INF
	var max_x: float = -INF
	for point: Vector2 in points:
		min_x = minf(min_x, point.x)
		max_x = maxf(max_x, point.x)
	if max_x <= min_x:
		return points
	var stretched: PackedVector2Array = []
	for point: Vector2 in points:
		var x_fraction: float = (point.x - min_x) / (max_x - min_x)
		stretched.append(Vector2(rect.position.x + x_fraction * rect.size.x, point.y))
	return stretched


## Adds a paper-coloured outline to `outlined`, for text directly on the table.
static func paper_outline(outlined: Label) -> void:
	outlined.add_theme_color_override("font_outline_color", PAPER)
	outlined.add_theme_constant_override("outline_size", 8)


## The Cadre's art for the current corruption stage.
static func cadre_art(cadre_id: String) -> Texture2D:
	return ArtStages.picture(ART.cadre_path(cadre_id))


## The ending's picture for the current corruption stage, or null if it has none.
static func ending_art(ending_id: String) -> Texture2D:
	return ArtStages.picture(ART.ending_path(ending_id))


## A modifier's rules text, with a note when a Cadre also counts for the teammate's plays.
static func rule_text(controller: RunController, modifier_id: String) -> String:
	var rule: String = controller.texts.modifier_text(modifier_id)
	if controller.items.counts_for_teammate(modifier_id):
		rule += " " + TranslationServer.translate("modifier.counts_for_teammate")
	# A held Cadre with run state adds its current standing.
	var standing: String = controller.items.cadre_standing(modifier_id).line
	if not standing.is_empty():
		rule += " " + standing
	return rule
