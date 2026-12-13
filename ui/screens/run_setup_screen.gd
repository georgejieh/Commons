class_name RunSetupScreen
extends Control
## Run setup page: the player's name and generation, what the last generation left, household
## papers and stake tickets to pick (locked ones show how they unlock), the rules of the chosen
## stake, then Start and Back. It opens on Poor Peasants and the highest unlocked stake. The
## page scrolls when the screen is short. With `--demo` it shows a simple form that starts the
## demo.

## Gap between the page and the screen edge, in pixels.
const PAGE_MARGIN: int = 40
## Inner padding of the paper, in pixels.
const SHEET_PADDING: int = 26
## Minimum size of a household paper, open or blank, in pixels.
const PAPER_MIN: Vector2 = Vector2(220, 210)
## Font size of a household's name at the standard text size.
const NAME_SIZE: int = 26
## Font size of the chosen stake's rules at the standard text size.
const RULES_SIZE: int = 20
## Font size of the inherited line and the base stake rule at the standard text size.
const LINE_SIZE: int = 22
## Stretch ratio of the household papers relative to the space left under the rules.
const PAPERS_SHARE: float = 6.0
## Gap between the page's rows for each text size level; smaller at larger sizes.
const ROW_GAPS: Array[int] = [20, 14, 10]
## Minimum width of the rules label beside the stake heading, in pixels.
const RULES_WIDTH: float = 960.0

var _app: App
var _view: SetupView
var _household: String = ""
var _stake: int = 0
## Seed chosen when the page opens, so the shown name matches the run Start begins.
var _seed: int = 0
var _papers: Array[AgedSheet] = []
var _tickets: Array[StakeTicket] = []
## Created only for the full run page, so the demo form leaves no orphan nodes.
var _rules: Label
var _scroll: ScrollContainer
var _start: Button
var _back: Button


## Builds the page, or the simple demo form with `--demo`; call once.
func open(app: App) -> void:
	_app = app
	if app.demo:
		_open_demo(app)
		return
	_seed = _drawn_seed()
	_view = SetupView.of(Saves.profile_service(), _seed)
	_household = _view.default_household()
	_stake = _view.top_stake
	_rules = ScreenKit.label("", RULES_SIZE)
	_scroll = ScrollContainer.new()
	var page: VBoxContainer = _page()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.add_child(_choices())
	ScrollFade.over(_scroll)
	page.add_child(_scroll)
	_reserve_rules()
	_start = ScreenKit.button(tr("setup.start"), CommonsTheme.PRIMARY)
	_start.pressed.connect(_begin)
	_back = ScreenKit.button(tr("setup.back"), CommonsTheme.GHOST)
	_back.pressed.connect(app.back)
	page.add_child(ScreenKit.row([_start, _back]))
	_wire_focus()
	_show_choice()
	ScreenKit.reveal(page)
	_start.grab_focus()


# Builds the choices column: heading, inherited line, households, stakes and the stake rules.
func _choices() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", ROW_GAPS[TextSize.level()])
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var values: Dictionary[String, Variant] = {
		"name": _view.player_name, "number": _view.generation
	}
	column.add_child(ScreenKit.header(tr("setup.eyebrow"), tr("setup.named").format(values)))
	if not _view.inherited.is_empty():
		column.add_child(ScreenKit.label(_view.inherited, LINE_SIZE))
	column.add_child(_heading(tr("setup.household")))
	var households: HBoxContainer = _household_row()
	households.size_flags_vertical = Control.SIZE_EXPAND_FILL
	households.size_flags_stretch_ratio = PAPERS_SHARE
	column.add_child(households)
	# The chosen stake's rules sit beside its heading, above the tickets.
	var stake_heading: HBoxContainer = ScreenKit.row([_heading(tr("setup.stake")), _rules], 28)
	_rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(stake_heading)
	column.add_child(_stake_row())
	var filler: Control = Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(filler)
	return column


## Goes back on cancel (Escape or gamepad B), like the Back button.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenKit.take_cancel(self, event):
		_app.back()


## The household papers in order, for tests.
func papers() -> Array[AgedSheet]:
	return _papers.duplicate()


## The stake tickets in order, for tests.
func tickets() -> Array[StakeTicket]:
	return _tickets.duplicate()


## Id of the chosen household, for tests.
func household() -> String:
	return _household


## The chosen stake level, for tests.
func stake() -> int:
	return _stake


## The rules text shown for the chosen stake, for tests.
func rules_text() -> String:
	return _rules.text


## The scroll that holds the page's choices, for tests.
func scroll() -> ScrollContainer:
	return _scroll


## The Start button, for tests.
func start_button() -> Button:
	return _start


## The seed the run will start with.
func run_seed() -> int:
	return _seed


## The player's name shown on the page, or "" on the demo form, for tests.
func player_name() -> String:
	return _view.player_name if _view != null else ""


func _page() -> VBoxContainer:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ScreenKit.cover(ScreenKit.ART.title_night))
	var margin: MarginContainer = ScreenKit.margins(PAGE_MARGIN, PAGE_MARGIN)
	add_child(margin)
	var sheet: PanelContainer = PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", ScreenKit.paper_style(SHEET_PADDING))
	margin.add_child(sheet)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", ScreenKit.STYLE.gap)
	sheet.add_child(page)
	return page


# Reserves height for the longest rules text of any open stake, so choosing a stake moves nothing.
func _reserve_rules() -> void:
	var max_lines: int = 1
	for sheet: UnlockSheet in _view.stakes:
		if sheet.open:
			max_lines = maxi(max_lines, _view.stake_rules(sheet.index).size())
	var line_gap: int = _rules.get_theme_constant("line_spacing")
	var rules_height: float = max_lines * _rules.get_line_height() + (max_lines - 1) * line_gap
	_rules.custom_minimum_size = Vector2(RULES_WIDTH, rules_height)


func _heading(text: String) -> Label:
	var heading: Label = ScreenKit.styled(text, CommonsTheme.TITLE)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	ScreenKit.paper_outline(heading)
	return heading


func _household_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for sheet: UnlockSheet in _view.households:
		var paper: AgedSheet = _household_paper(sheet)
		paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(paper)
		_papers.append(paper)
	return row


# An open household's paper, or a blank sheet for a locked one.
func _household_paper(sheet: UnlockSheet) -> AgedSheet:
	if not sheet.open:
		return AgedSheet.blank(sheet.locked_line, PAPER_MIN, sheet.index)
	var paper: AgedSheet = AgedSheet.new(PAPER_MIN.x, sheet.index)
	paper.custom_minimum_size = PAPER_MIN
	paper.choosable = true
	paper.accessibility_name = sheet.name
	paper.accessibility_description = sheet.text
	var title: Label = ScreenKit.label(sheet.name, NAME_SIZE)
	title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	paper.column().add_child(title)
	paper.column().add_child(ScreenKit.label(sheet.text, RULES_SIZE))
	paper.chosen.connect(_pick_household.bind(sheet.id))
	return paper


func _stake_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for sheet: UnlockSheet in _view.stakes:
		var ticket_text: String = sheet.name if sheet.open else sheet.locked_line
		# Stakes past the next have no name yet, so they show a generic unlock hint.
		if ticket_text.is_empty():
			ticket_text = tr("unlock.win_before")
		var ticket: StakeTicket = StakeTicket.new(sheet.index, sheet.open, ticket_text)
		ticket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sheet.open:
			ticket.pressed.connect(_pick_stake.bind(sheet.index))
		row.add_child(ticket)
		_tickets.append(ticket)
	return row


func _wire_focus() -> void:
	for paper: AgedSheet in _papers:
		paper.focus_neighbor_bottom = paper.get_path_to(_tickets[0])
	for ticket: StakeTicket in _tickets:
		ticket.focus_neighbor_top = ticket.get_path_to(_papers[0])
		ticket.focus_neighbor_bottom = ticket.get_path_to(_start)


func _pick_household(household_id: String) -> void:
	_household = household_id
	_show_choice()


func _pick_stake(stake_number: int) -> void:
	_stake = stake_number
	_show_choice()


func _show_choice() -> void:
	for index: int in _papers.size():
		_papers[index].selected = _view.households[index].id == _household
	for ticket: StakeTicket in _tickets:
		ticket.picked = ticket.stake == _stake
	# Up from Start and Back goes to the picked stake.
	for button: Button in [_start, _back]:
		button.focus_neighbor_top = button.get_path_to(_tickets[_stake])
	_rules.text = "\n".join(_view.stake_rules(_stake))


func _begin() -> void:
	if _app.new_run(_seed, true, _household, _stake):
		_app.show_screen(ScreenId.SET_INTRO, true)


func _drawn_seed() -> int:
	return _app.fixed_seed if _app.fixed_seed != 0 else int(Time.get_unix_time_from_system())


# The demo form: one ticket for the base stake; Start begins the demo.
func _open_demo(app: App) -> void:
	var sheet: VBoxContainer = ScreenKit.centered_sheet(self, ScreenKit.ART.title_night)
	sheet.add_child(ScreenKit.header(tr("setup.eyebrow"), tr("setup.title")))
	var base: Button = ScreenKit.button(tr("setup.stake_base"), CommonsTheme.SECONDARY)
	base.toggle_mode = true
	base.button_pressed = true
	sheet.add_child(base)
	sheet.add_child(ScreenKit.label(tr("setup.stake_base_text"), LINE_SIZE))
	sheet.add_child(ScreenKit.styled(tr("setup.locked"), CommonsTheme.CAPTION))
	_start = ScreenKit.button(tr("setup.start"), CommonsTheme.PRIMARY)
	_start.pressed.connect(
		func() -> void:
			app.new_run(_drawn_seed())
			app.show_screen(ScreenId.SET_INTRO, true)
	)
	_back = ScreenKit.button(tr("setup.back"), CommonsTheme.GHOST)
	_back.pressed.connect(app.back)
	sheet.add_child(ScreenKit.row([_start, _back]))
	ScreenKit.reveal(sheet)
	_start.grab_focus()
