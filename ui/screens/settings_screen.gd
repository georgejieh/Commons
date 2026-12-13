class_name SettingsScreen
extends Control
## Settings page: a settings sheet beside a sheet with the card back choices and the
## family name (changeable between runs). Changes apply at once and are saved on leaving.
## A text size change rebuilds the page. Buttons open the Controls and Window screens.

## Font size of the family name at the standard text size.
const NAME_SIZE: int = 30
## Font size of the note explaining why the name cannot change, at the standard size.
const NOTE_SIZE: int = 20

## Label showing the family name, beside the Change button.
var family_line: Label
var _app: App = null
var _card_backs: CardBackRow
var _change: Button = null
var _sheets: HBoxContainer
var _scroll: ScrollContainer


## Builds the page; called again when the text size changes.
func open(app: App) -> void:
	if _app == null:
		Settings.changed.connect(_on_setting)
	_app = app
	var column: VBoxContainer = ScreenKit.page(self)
	column.add_child(ScreenKit.header(tr("settings.eyebrow"), tr("settings.title")))
	var backs: VBoxContainer = ScreenKit.card(Vector2(0, 0))
	_card_backs = CardBackRow.new(CardBacks.profile_runs())
	backs.add_child(_card_backs)
	# Both sheets get the same height; the spacer pushes the name to the bottom.
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backs.add_child(spacer)
	backs.add_child(_family_name(app))
	var panel: Control = SettingsPanel.build(false)
	var sheet_row: HBoxContainer = ScreenKit.row([panel, ScreenKit.card_panel(backs)])
	sheet_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_sheets = sheet_row
	# The sheets fit at every text size; if taller they scroll, follow focus and fade at the
	# cut, so Back and the header stay on screen.
	var scroller: ScrollContainer = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# As wide as the sheets, so the scrollbar sits next to them.
	scroller.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroller.add_child(sheet_row)
	ScrollFade.over(scroller)
	_scroll = scroller
	column.add_child(scroller)
	var back: Button = ScreenKit.button(tr("settings.back"), CommonsTheme.PRIMARY)
	back.pressed.connect(_leave)
	# The page buttons sit beside Back so they are never cut off.
	var row: Array[Control] = [back]
	row.append_array(
		SettingsPanel.pages(_open.bind(ScreenId.CONTROLS), _open.bind(ScreenId.WINDOW))
	)
	column.add_child(ScreenKit.row(row))
	ScreenKit.reveal(column)
	back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if ScreenKit.take_cancel(self, event):
		_leave()


## Saves settings and returns to the previous page.
func _leave() -> void:
	Settings.save()
	_app.back()


func _open(screen_id: String) -> void:
	Settings.save()
	_app.show_screen(screen_id)


func _on_setting(key: String) -> void:
	if key == TextSize.SETTING and is_inside_tree():
		_rebuild.call_deferred()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	ScreenKit.clear_page(self)
	_change = null
	open(_app)
	SettingsPanel.chosen_text_size(self).grab_focus()


## The two sheets, left to right, for tests.
func sheets() -> Array[Control]:
	var result: Array[Control] = []
	for sheet: Node in _sheets.get_children():
		result.append(sheet as Control)
	return result


## The scroll container holding the sheets, for tests.
func scroll() -> ScrollContainer:
	return _scroll


## The card back row, for tests.
func card_backs() -> CardBackRow:
	return _card_backs


## The Change-name button, or null while a saved run or tutorial blocks renaming.
func change_button() -> Button:
	return _change


## Text of the family name label, for tests.
func name_line() -> String:
	return family_line.text


## Family name with a Change button, or the reason it cannot change while a run is saved
## or the tutorial is running.
func _family_name(app: App) -> VBoxContainer:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_child(ScreenKit.eyebrow(tr("settings.family_name")))
	family_line = ScreenKit.label(Surnames.of_profile(Saves.profile_service()), NAME_SIZE)
	# One line: a wrapping label beside a button is given a letter's width.
	family_line.autowrap_mode = TextServer.AUTOWRAP_OFF
	var running: bool = app.has_saved_run() or app.arrival.is_running()
	if running:
		block.add_child(family_line)
		block.add_child(ScreenKit.label(tr("settings.name_locked"), NOTE_SIZE))
		return block
	_change = ScreenKit.button(tr("settings.change_name"), CommonsTheme.SECONDARY)
	_change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_change.pressed.connect(
		func() -> void:
			Settings.save()
			app.show_screen(ScreenId.SURNAME)
	)
	block.add_child(ScreenKit.row([family_line, _change]))
	return block
