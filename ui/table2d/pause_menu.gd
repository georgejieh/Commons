class_name PauseMenu
extends Control
## The in-game menu, opened with the Menu button or Escape: resume, settings, title,
## abandon the run or quit. Abandoning asks first and clears the save. While open it blocks
## input below it and returns focus to the last focused control on close.

## Emitted when the menu closes; the table's event queue starts running again.
signal resumed
## The player chose to go back to the title.
signal title_chosen
## The player chose to quit the game.
signal quit_chosen
## The player chose to read the dossier.
signal dossier_chosen
## The player chose to see the last round's summary.
signal last_round_chosen
## The player confirmed abandoning the run.
signal abandoned
## At the table, the player asked for the deck sheet.
signal deck_chosen

## Colour and opacity of the dim behind the menu.
const DIM: Color = Color(0.07, 0.07, 0.07, 0.8)
## Canvas layer of the menu: above KeywordTips.LAYER, below the screen wipe and
## PostProcess.LAYER.
const LAYER: int = KeywordTips.LAYER + 5

## True for the table's menu, whose settings sheet notes that a new text size reaches the
## table at the next deal. Set before the menu enters the tree.
var at_table: bool = false
## The first page, with the ways out.
var main: VBoxContainer
## The settings page.
var settings: VBoxContainer
## The abandon-run confirmation page.
var confirm: VBoxContainer
## The window settings page.
var window: VBoxContainer
var _app: App = null
var _stack: VBoxContainer = VBoxContainer.new()
## Text size the pages were built at, and the size when the menu opened.
var _built_size: int = -1
var _opened_size: int = -1
var _controls: ControlsPage
var _resume: Button
var _keep: Button
var _abandon: Button
## Weak reference to the control that had focus when the menu opened; refocused on close.
var _focus_before: WeakRef = null


func _ready() -> void:
	# Set both anchors and offsets; anchors alone would keep the current (zero) size.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_stack)
	_build_pages()
	visible = false
	Settings.changed.connect(_on_setting)


## Builds the five pages at the current text size.
func _build_pages() -> void:
	for page: Node in _stack.get_children():
		_stack.remove_child(page)
		page.queue_free()
	_built_size = TextSize.level()
	main = _menu()
	settings = _settings_page()
	confirm = _confirm_page()
	_controls = ControlsPage.new(true)
	_controls.left.connect(_back_to_settings.bind(SettingsPanel.controls_button(settings)))
	window = _window_page()
	_stack.add_child(main)
	_stack.add_child(settings)
	_stack.add_child(confirm)
	_stack.add_child(_controls)
	_stack.add_child(window)


## Rebuilds the pages when the text size setting changes, staying on the settings page with
## focus on the text size control.
func _on_setting(key: String) -> void:
	if key == TextSize.SETTING and visible:
		_rebuild_on_settings.call_deferred()


func _rebuild_on_settings() -> void:
	if _built_size == TextSize.level():
		return
	_build_pages()
	_show_page(settings)
	SettingsPanel.chosen_text_size(settings).grab_focus()


## Connects the menu's exit signals to `app`'s screens.
func wire(app: App) -> void:
	_app = app
	title_chosen.connect(func() -> void: app.show_screen(ScreenId.TITLE, true))
	quit_chosen.connect(func() -> void: app.get_tree().quit())
	dossier_chosen.connect(func() -> void: app.show_screen(ScreenId.DOSSIER))
	last_round_chosen.connect(func() -> void: app.show_screen(ScreenId.ROUND_SUMMARY))
	abandoned.connect(app.leave_run)


## Opens the menu on its first page, rebuilding the pages first if the text size changed.
## Cancels any drag and hides keyword slips and tooltips of what is under the pointer.
func open() -> void:
	if _built_size != TextSize.level():
		_build_pages()
	_opened_size = TextSize.level()
	_focus_before = weakref(get_viewport().gui_get_focus_owner())
	get_viewport().gui_cancel_drag()
	KeywordTips.put_away()
	visible = true
	move_to_front()
	# Re-resolve what is under the pointer, now the dim, so the page's hover and tooltip clear.
	get_viewport().update_mouse_cursor_state()
	_show_page(main)


## Saves the settings, closes the menu, restores focus and emits `resumed`.
func close() -> void:
	Settings.save()
	visible = false
	var previous_object: Object = _focus_before.get_ref() if _focus_before != null else null
	var previous_focus: Control = previous_object as Control
	if (
		previous_focus != null
		and previous_focus.is_visible_in_tree()
		and previous_focus.focus_mode != Control.FOCUS_NONE
	):
		previous_focus.grab_focus()
	resumed.emit()
	if _app != null and _opened_size != TextSize.level():
		_opened_size = TextSize.level()
		SettingsPanel.rebuild_screen(_app)


func _menu() -> VBoxContainer:
	var sheet: VBoxContainer = SheetPad.column(ScreenKit.card(Vector2(460, 0)))
	sheet.add_theme_constant_override("separation", 14)
	sheet.add_child(ScreenKit.header(tr("pause.eyebrow"), tr("pause.title"), ScreenKit.INK))
	_resume = _wide(tr("pause.resume"), CommonsTheme.PRIMARY, close)
	sheet.add_child(_resume)
	if at_table:
		sheet.add_child(_wide(tr("deck.open"), CommonsTheme.SECONDARY, _leave.bind(deck_chosen)))
	sheet.add_child(_wide(tr("dossier.open"), CommonsTheme.SECONDARY, _leave.bind(dossier_chosen)))
	sheet.add_child(
		_wide(tr("pause.last_round"), CommonsTheme.SECONDARY, _leave.bind(last_round_chosen))
	)
	var to_settings: Callable = func() -> void: _show_page(settings)
	sheet.add_child(_wide(tr("pause.settings"), CommonsTheme.SECONDARY, to_settings))
	sheet.add_child(_wide(tr("pause.to_title"), CommonsTheme.GHOST, _leave.bind(title_chosen)))
	var ask: Callable = func() -> void: _show_page(confirm)
	sheet.add_child(_wide(tr("menu.abandon"), CommonsTheme.GHOST, ask))
	sheet.add_child(_wide(tr("pause.quit"), CommonsTheme.GHOST, _leave.bind(quit_chosen)))
	sheet.add_child(ScreenKit.styled(tr("pause.saved"), CommonsTheme.CAPTION))
	var wrapper: VBoxContainer = VBoxContainer.new()
	wrapper.add_child(ScreenKit.card_panel(sheet))
	return wrapper


func _settings_page() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	var to_controls: Callable = func() -> void: _show_page(_controls)
	var to_window: Callable = func() -> void: _show_page(window)
	page.add_child(SettingsPanel.build(at_table, to_controls, to_window))
	var back: Callable = func() -> void: _show_page(main)
	page.add_child(_wide(tr("settings.back"), CommonsTheme.PRIMARY, back))
	return page


func _window_page() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	page.add_child(WindowSheet.build())
	var back: Callable = _back_to_settings.bind(SettingsPanel.window_button(settings))
	page.add_child(_wide(tr("settings.back"), CommonsTheme.PRIMARY, back))
	return page


## Builds the abandon confirmation page. Keep playing has focus, so an accidental accept
## keeps the run.
func _confirm_page() -> VBoxContainer:
	var sheet: VBoxContainer = SheetPad.column(ScreenKit.card(Vector2(460, 0)))
	sheet.add_theme_constant_override("separation", 14)
	sheet.add_child(ScreenKit.header(tr("pause.eyebrow"), tr("menu.abandon"), ScreenKit.INK))
	sheet.add_child(ScreenKit.label(tr("menu.abandon.confirm"), 24, ScreenKit.INK))
	_keep = _wide(tr("menu.abandon.no"), CommonsTheme.PRIMARY, close)
	sheet.add_child(_keep)
	_abandon = _wide(tr("menu.abandon.yes"), CommonsTheme.GHOST, _leave.bind(abandoned))
	sheet.add_child(_abandon)
	var wrapper: VBoxContainer = VBoxContainer.new()
	wrapper.add_child(ScreenKit.card_panel(sheet))
	return wrapper


## Shows `page` with focus on its first control.
func _show_page(page: VBoxContainer) -> void:
	for candidate: VBoxContainer in [main, settings, confirm, _controls, window]:
		candidate.visible = candidate == page
	UiMotion.enter([page] as Array[Control])
	if page == main:
		_resume.grab_focus()
	elif page == confirm:
		_keep.grab_focus()
	elif page == _controls:
		_controls.focus_first()
	elif page == window:
		WindowSheet.chosen_mode(window).grab_focus()
	else:
		# The settings sheet's first control, so keyboard or gamepad can reach Controls.
		var first: Control = settings.find_next_valid_focus()
		if first != null:
			first.grab_focus()


## Returns from the Controls or Window page to settings, focusing `ticket`, the button that
## opened it.
func _back_to_settings(ticket: Button) -> void:
	_show_page(settings)
	ticket.grab_focus()


## The Controls page, for tests.
func controls_page() -> ControlsPage:
	return _controls


## True while the menu is asking whether to abandon the run.
func is_confirming() -> bool:
	return visible and confirm.visible


## The confirm page's button that keeps the run, for tests.
func keep_button() -> Button:
	return _keep


## The confirm page's button that abandons the run, for tests.
func abandon_button() -> Button:
	return _abandon


func _leave(chosen: Signal) -> void:
	Settings.save()
	visible = false
	chosen.emit()


func _wide(text: String, kind: String, action: Callable) -> Button:
	var wide_button: Button = ScreenKit.button(text, kind)
	wide_button.size_flags_horizontal = Control.SIZE_FILL
	wide_button.pressed.connect(action)
	return wide_button


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		# Cancel on the confirmation goes back to the menu, not past it.
		if confirm.visible:
			_show_page(main)
		elif window.visible:
			_back_to_settings(SettingsPanel.window_button(settings))
		else:
			close()
		get_viewport().set_input_as_handled()
