class_name ArrivalScreen
extends Control
## The Arrival page (ADR 0026), offered on a first launch after the content note: one
## line from the brigade office, then Sit in, which starts the arrival, or Skip, which
## asks once and goes to the title. Sit in has the focus. Everything on the sheet keeps
## well inside its printed border and stands on the sheet's middle: the heading, the line
## and the two buttons together. The sheet has no small line over its heading, and its
## foot is deeper than its head by the room a heading's capitals leave over themselves, so
## the block sits level between the border's top and bottom.

## The arrival's words, at Standard.
const TEXT_SIZE: int = 28
## Inside the sheet's paper at every side, in pixels: the printed rule is about 18 px in,
## and the words and buttons keep 26 px inside it, a little more than the rule's own margin.
const PADDING: int = 44
## More paper under the buttons than over the heading's line: about what the heading's
## type leaves empty over its capitals, so the two gaps look the same.
const FOOT: int = 32

var _panel: PanelContainer
var _title: Label
var _line: Label
var _sit_in: Button
var _skip: Button
var _confirm: SkipConfirm = SkipConfirm.new()


## Builds the page for app, whose arrival Sit in starts and Skip abandons once confirmed, and gives
## Sit in the focus.
func open(app: App) -> void:
	var sheet: VBoxContainer = ScreenKit.centered_sheet(self, ScreenKit.ART.title_night)
	_panel = ScreenKit.card_panel(sheet) as PanelContainer
	var paper: StyleBox = _panel.get_theme_stylebox("panel").duplicate()
	paper.set_content_margin_all(PADDING)
	paper.content_margin_bottom = PADDING + FOOT
	_panel.add_theme_stylebox_override("panel", paper)
	_title = ScreenKit.styled(tr("tutorial.arrival.title"), CommonsTheme.HEADLINE)
	_title.add_theme_color_override("font_color", ScreenKit.RED)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(_title)
	_line = ScreenKit.label(tr("tutorial.arrival.text"), TEXT_SIZE)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(_line)
	_sit_in = ScreenKit.button(tr("tutorial.arrival.sit_in"), CommonsTheme.PRIMARY)
	_sit_in.pressed.connect(func() -> void: app.arrival.start())
	_skip = ScreenKit.button(tr("tutorial.skip"), CommonsTheme.GHOST)
	_skip.pressed.connect(_confirm.ask)
	var buttons: HBoxContainer = ScreenKit.row([_sit_in, _skip])
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet.add_child(buttons)
	add_child(_confirm)
	_confirm.skipped.connect(func() -> void: app.arrival.skip())
	ScreenKit.reveal(sheet)
	_sit_in.grab_focus()


## The sheet's paper, for tests.
func sheet_panel() -> PanelContainer:
	return _panel


## The page's heading, for tests.
func title_label() -> Label:
	return _title


## The page's line, for tests.
func line_label() -> Label:
	return _line


## The Sit in button, for tests and the walks.
func sit_in_button() -> Button:
	return _sit_in


## The Skip button, for tests and the walks.
func skip_button() -> Button:
	return _skip


## The question Skip asks before it goes to the title, for tests and the walks.
func confirm() -> SkipConfirm:
	return _confirm


## The page's line, for tests.
func text() -> String:
	return tr("tutorial.arrival.text")
