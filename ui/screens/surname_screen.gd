class_name SurnameScreen
extends Control
## Page for choosing the family surname: a text field, surname tickets, Random and Confirm.
## The field opens focused with a surname already in it. On a first launch it passes the
## surname to the tutorial, which saves it with the profile; from Settings it saves the
## profile and goes back. Works with keyboard, gamepad and mouse.

## Number of surname tickets per grid row.
const COLUMNS: int = 8
## Font size of the name in the field at the standard text size.
const FIELD_SIZE: int = 40
## Width in pixels of the field and the slip behind it.
const FIELD_WIDTH: float = 420.0
## Font size of the note under the field (why a name is refused) at the standard size.
const NOTE_SIZE: int = 22
## Minimum height in pixels of the paper slip behind the field.
const FIELD_HEIGHT: float = 80.0
## Wear seed for the slip; differs from the tickets' seeds.
const FIELD_SEED: int = 120
## Text insets of the field in pixels (left, top, right, bottom); the left clears the band.
const FIELD_INSET: Vector4 = Vector4(24, 6, 16, 14)

var _app: App
## True when the page is changing an existing profile's surname from Settings.
var _renaming: bool = false
var _field: LineEdit = LineEdit.new()
var _paper: Control = Control.new()
var _note: Label
var _tickets: Array[SurnameTicket] = []
var _random: Button
var _confirm: Button
## Seed for Random; taken when the page opens and advanced on each press.
var _seed: int = 0


## Builds the page with a surname in the field and the field focused; call once.
func open(app: App) -> void:
	_app = app
	_renaming = not app.arrival.first_launch
	_seed = int(Time.get_ticks_usec())
	var sheet: VBoxContainer = ScreenKit.centered_sheet(self, ScreenKit.ART.title_night)
	sheet.add_child(ScreenKit.header(tr("surname.eyebrow"), tr("surname.title")))
	_field.max_length = Surnames.LONGEST
	_field.custom_minimum_size = Vector2(FIELD_WIDTH, 0)
	_field.add_theme_font_size_override("font_size", TextSize.px(FIELD_SIZE))
	_field.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_field.text_changed.connect(_on_typed)
	_field.text_submitted.connect(func(_text: String) -> void: confirm())
	sheet.add_child(_field_on_paper())
	_note = ScreenKit.label("", NOTE_SIZE, ScreenKit.PICKED)
	sheet.add_child(_note)
	sheet.add_child(_ticket_grid())
	_random = ScreenKit.button(tr("surname.random"), CommonsTheme.SECONDARY)
	_random.pressed.connect(func() -> void: _put(Surnames.pick(_next_seed())))
	_confirm = ScreenKit.button(tr("surname.confirm"), CommonsTheme.PRIMARY)
	_confirm.pressed.connect(confirm)
	sheet.add_child(ScreenKit.row([_confirm, _random]))
	_wire_focus()
	var current: String = Surnames.of_profile(Saves.profile_service())
	_put(current if _renaming else Surnames.pick(_next_seed()))
	ScreenKit.reveal(sheet)
	# Focus alone leaves the field waiting for Enter before editing, so start editing explicitly.
	_field.grab_focus()
	_field.edit()
	_field.caret_column = _field.text.length()


## Accepts the surname in the field, or shows why it is refused.
func confirm() -> void:
	var surname: String = _field.text
	var refusal_text: String = Surnames.refusal(surname)
	_note.text = refusal_text
	if not refusal_text.is_empty():
		return
	if _renaming:
		Surnames.change(Saves.profile_service(), surname)
		_app.back()
		return
	_app.arrival.surname = surname
	_app.show_screen(_app.arrival.next_screen(), true)


## The surname field, for tests.
func field() -> LineEdit:
	return _field


## The paper slip behind the field.
func field_paper() -> Control:
	return _paper


## The surname tickets in the order offered, for tests.
func tickets() -> Array[SurnameTicket]:
	return _tickets.duplicate()


## The Random button, which picks one of the offered surnames; for tests.
func random_button() -> Button:
	return _random


## The Confirm button, for tests.
func confirm_button() -> Button:
	return _confirm


## The text explaining why a surname was refused, or "".
func note() -> String:
	return _note.text


func _ticket_grid() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	var offered: Array[String] = Surnames.offered()
	for index: int in offered.size():
		var ticket: SurnameTicket = SurnameTicket.new(offered[index], index)
		ticket.pressed.connect(_put.bind(offered[index]))
		grid.add_child(ticket)
		_tickets.append(ticket)
	return grid


## The field on a worn paper slip (like the tickets), ringed in gold while focused.
func _field_on_paper() -> Control:
	_paper.custom_minimum_size = Vector2(FIELD_WIDTH, FIELD_HEIGHT)
	_paper.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_paper)
	for style: String in ["normal", "focus", "read_only"]:
		var bare: StyleBoxEmpty = StyleBoxEmpty.new()
		bare.content_margin_left = FIELD_INSET.x
		bare.content_margin_top = FIELD_INSET.y
		bare.content_margin_right = FIELD_INSET.z
		bare.content_margin_bottom = FIELD_INSET.w
		_field.add_theme_stylebox_override(style, bare)
	var ink: Color = BowlGrime.faded(ScreenKit.TICKET_INK, BowlGrime.wear())
	for color_name: String in ["font_color", "font_selected_color", "caret_color"]:
		_field.add_theme_color_override(color_name, ink)
	_field.add_theme_color_override("selection_color", Color(ScreenKit.PICKED, 0.3))
	_paper.add_child(_field)
	var field_height: float = maxf(FIELD_HEIGHT, _field.get_combined_minimum_size().y)
	_paper.custom_minimum_size = Vector2(FIELD_WIDTH, field_height)
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_field.focus_entered.connect(_paper.queue_redraw)
	_field.focus_exited.connect(_paper.queue_redraw)
	return _paper


func _draw_paper() -> void:
	var wear_amount: float = BowlGrime.wear()
	var rect: Rect2 = Rect2(Vector2.ZERO, _paper.size)
	PaperTicket.draw(_paper, rect, wear_amount, FIELD_SEED, ScreenKit.WORN_PRINT)
	if _field.has_focus():
		var ring: Color = Color(BowlGrime.aged(ScreenKit.FOCUS_RING, wear_amount * 0.5), 0.9)
		_paper.draw_rect(rect.grow(2.5), ring, false, 3.0)


## Connects focus neighbours: field to the first ticket row, last row to Confirm and back.
func _wire_focus() -> void:
	_field.focus_neighbor_bottom = _field.get_path_to(_tickets[0])
	for index: int in _tickets.size():
		var ticket: SurnameTicket = _tickets[index]
		if index < COLUMNS:
			ticket.focus_neighbor_top = ticket.get_path_to(_field)
		if index >= _tickets.size() - COLUMNS:
			ticket.focus_neighbor_bottom = ticket.get_path_to(_confirm)
	for button: Button in [_confirm, _random]:
		button.focus_neighbor_top = button.get_path_to(_tickets[_tickets.size() - COLUMNS])


## Sets the field to `surname`, as if typed or picked.
func _put(surname: String) -> void:
	_field.text = surname
	_field.caret_column = surname.length()
	_on_typed(surname)


## Strips disallowed characters from the field and marks the matching ticket.
func _on_typed(typed: String) -> void:
	var kept: String = Surnames.clean(typed)
	if kept != typed:
		var caret: int = mini(_field.caret_column, kept.length())
		_field.text = kept
		_field.caret_column = caret
	_note.text = ""
	for ticket: SurnameTicket in _tickets:
		ticket.picked = ticket.surname == kept


func _next_seed() -> int:
	_seed += 1
	return _seed
