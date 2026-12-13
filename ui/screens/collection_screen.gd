class_name CollectionScreen
extends Control
## Collection page listing every Cadre, Campaign, Directive, Reform and envelope either shop
## sells, one heading per kind, with a line at the top saying how many are open. An open item
## shows its name and rules (a Cadre also its art); a locked one is a blank aged sheet saying
## only when it opens, with nothing in its text, tooltip or accessible name that names it. The
## sections scroll, and the scroll follows keyboard and gamepad focus.

## Size of a Cadre's art, or of the empty frame standing in for it, in pixels.
const ART_SIZE: Vector2 = Vector2(128, 168)
## Width of an open item's card, in pixels.
const CARD_WIDTH: float = 480.0
## Width of the rules beside a Cadre's art, in pixels.
const RULES_WIDTH: float = 280.0
## Width of rules with no art beside them: the card's width less its padding.
const WIDE_RULES: float = 420.0
## Height of a locked sheet, in pixels.
const LOCKED_HEIGHT: float = 150.0
## Padding of the page's paper sheet, in pixels.
const SHEET_PADDING: int = 28
## Gap between cards, across and down, in pixels.
const GAP: int = 20
## Space kept between the last card and the scroll bar, in pixels.
const BAR_ROOM: int = 24
## Size of the line saying how many are open, at standard text.
const LINE_SIZE: int = 22
## Size of a sheet's rules, at standard text.
const RULE_SIZE: int = 20

var _entries: Array[Control] = []
var _scroll: ScrollContainer = ScrollContainer.new()
var _open_line: Label

var _app: App


## Builds the page for `app`: the open line and every kind's sections in a scroll that follows
## focus.
func open(app: App) -> void:
	_app = app
	var view: CollectionView = CollectionView.of(Saves.profile_service())
	var page: VBoxContainer = ScreenKit.page(self, ScreenKit.ART.notice_wall)
	var sheet: PanelContainer = PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", ScreenKit.paper_style(SHEET_PADDING))
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.theme = ScreenKit.ink_theme()
	page.add_child(sheet)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", ScreenKit.STYLE.gap)
	sheet.add_child(column)
	column.add_child(ScreenKit.header(tr("coll.eyebrow"), tr("coll.title")))
	_open_line = ScreenKit.label(view.open_line(), LINE_SIZE)
	column.add_child(_open_line)
	var sections: VBoxContainer = VBoxContainer.new()
	sections.add_theme_constant_override("separation", 18)
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var keys: Array[String] = view.section_keys()
	for section: int in keys.size():
		sections.add_child(_heading(tr(keys[section])))
		sections.add_child(_flow(view.sheets(section)))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.add_child(sections)
	_scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ScrollFade.over(_scroll)
	column.add_child(_scroll)
	column.resized.connect(_fit_width.bind(column))
	var back: Button = ScreenKit.button(tr("coll.back"), CommonsTheme.PRIMARY)
	back.pressed.connect(app.back)
	column.add_child(back)
	ScreenKit.reveal(column)
	back.grab_focus()


## Cancel (Escape, or B on a pad) goes back, as the Back button does.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenKit.take_cancel(self, event):
		_app.back()


## Sets the scroll to the width of as many whole cards as fit across the sheet, plus the space
## for the scroll bar.
func _fit_width(column: VBoxContainer) -> void:
	var bar_width: float = _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var available: float = column.size.x - bar_width - BAR_ROOM
	var cards_across: int = maxi(1, floori((available + GAP) / (CARD_WIDTH + GAP)))
	var scroll_width: float = (
		cards_across * CARD_WIDTH + (cards_across - 1) * GAP + BAR_ROOM + bar_width
	)
	if absf(_scroll.custom_minimum_size.x - scroll_width) > 0.5:
		_scroll.custom_minimum_size.x = scroll_width


## Returns every sheet in order, section by section, open and locked, for tests.
func entries() -> Array[Control]:
	return _entries.duplicate()


## The scroll holding the sections, for tests.
func scroll() -> ScrollContainer:
	return _scroll


## The line saying how many are open.
func open_line() -> String:
	return _open_line.text


func _heading(text: String) -> Label:
	return ScreenKit.styled(text, CommonsTheme.TITLE)


func _flow(sheets: Array[UnlockSheet]) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", GAP)
	flow.add_theme_constant_override("v_separation", GAP)
	for sheet: UnlockSheet in sheets:
		var entry: Control = _entry(sheet) if sheet.open else _blank(sheet)
		flow.add_child(entry)
		_entries.append(entry)
	return flow


## Returns a blank focusable sheet for a locked item, saying only when it opens.
func _blank(sheet: UnlockSheet) -> Control:
	var size_wanted: Vector2 = Vector2(CARD_WIDTH, LOCKED_HEIGHT)
	return AgedSheet.blank(sheet.locked_line, size_wanted, _entries.size())


## Returns the card for one open item. It takes focus so the arrows and d-pad walk the sheets
## and the scroll follows; a gold ring shows the focus.
func _entry(sheet: UnlockSheet) -> Control:
	var card: VBoxContainer = ScreenKit.card(Vector2(CARD_WIDTH, 0))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var rules_width: float = WIDE_RULES
	if not sheet.art_id.is_empty():
		row.add_child(_art(sheet.art_id))
		rules_width = RULES_WIDTH
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title: Label = ScreenKit.styled("", CommonsTheme.TITLE)
	title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	title.custom_minimum_size = Vector2(rules_width, 0)
	var title_size: int = TextSize.px(ScreenKit.STYLE.title_size)
	NameFit.apply(title, sheet.name, rules_width, title_size, TextSize.least(NameFit.LEAST))
	words.add_child(title)
	var rules: Label = ScreenKit.label(sheet.text, RULE_SIZE)
	rules.custom_minimum_size = Vector2(rules_width, 0)
	words.add_child(rules)
	row.add_child(words)
	card.add_child(row)
	var panel: Control = ScreenKit.card_panel(card)
	panel.focus_mode = Control.FOCUS_ALL
	panel.tooltip_text = Keywords.wrapped("%s\n%s" % [sheet.name, sheet.text])
	panel.accessibility_name = sheet.name
	panel.accessibility_description = sheet.text
	var ring: ReferenceRect = ReferenceRect.new()
	ring.editor_only = false
	ring.border_color = Color(BowlGrime.aged(ScreenKit.FOCUS_RING, BowlGrime.wear() * 0.5), 0.9)
	ring.border_width = 3.0
	ring.visible = false
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(ring)
	panel.focus_entered.connect(ring.set_visible.bind(true))
	panel.focus_exited.connect(ring.set_visible.bind(false))
	UiMotion.hoverable(panel)
	return panel


## Returns the Cadre's art, or the printed frame while it has none.
func _art(cadre_id: String) -> Control:
	if not ScreenKit.ART.has_cadre(cadre_id):
		return ArtFrame.new(ART_SIZE)
	var art: TextureRect = TextureRect.new()
	art.texture = ScreenKit.cadre_art(cadre_id)
	art.custom_minimum_size = ART_SIZE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return art
