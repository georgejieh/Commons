class_name ArrivalScreen
extends Control
## First-launch page shown after the content note: one line from the brigade office, a Sit in
## button that starts the arrival and a Skip button that asks for confirmation before going to
## the title. Sit in has the focus. The heading, line and buttons are centred inside the sheet.

## Size of the page text at the standard text size.
const TEXT_SIZE: int = 28
## Paper margin on every side of the sheet, in pixels. The printed rule is about 18 px in, so
## the content sits 26 px inside it.
const PADDING: int = 44
## Extra paper under the buttons, in pixels, matching the empty space the heading's type leaves
## above its capitals so the content looks vertically centred.
const FOOT: int = 32

var _panel: PanelContainer
var _title: Label
var _line: Label
var _sit_in: Button
var _skip: Button
var _confirm: SkipConfirm = SkipConfirm.new()


## Builds the page for `app`. Sit in starts the arrival; Skip abandons it once confirmed. Sit in
## gets the focus.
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


## The sheet's panel, for tests.
func sheet_panel() -> PanelContainer:
	return _panel


## The heading label, for tests.
func title_label() -> Label:
	return _title


## The text line label, for tests.
func line_label() -> Label:
	return _line


## The Sit in button, for tests and the walks.
func sit_in_button() -> Button:
	return _sit_in


## The Skip button, for tests and the walks.
func skip_button() -> Button:
	return _skip


## The confirmation shown when Skip is pressed, for tests and the walks.
func confirm() -> SkipConfirm:
	return _confirm


## The page's text line, for tests.
func text() -> String:
	return tr("tutorial.arrival.text")
