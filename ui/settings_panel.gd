class_name SettingsPanel
extends RefCounted
## Builds the settings sheet shared by the settings screen and the pause menu. Changes
## apply at once and the caller saves. Links to the Controls and Window pages.

## Volume settings, shown as sliders under Audio.
const VOLUMES: Array[String] = ["music_volume", "effects_volume", "voice_volume"]
## On/off settings, shown as toggles.
const TOGGLES: Array[String] = ["reduced_motion", "post_process", "no_flash", "show_hint"]
## Sliders from 0 to 1 under Display.
const DISPLAY_SLIDERS: Array[String] = ["horror_intensity"]
## Text size choices under Display, as string-key suffixes, Standard first.
const TEXT_SIZES: Array[String] = ["standard", "large", "largest"]
## Node name template of each text size's box.
const TEXT_SIZE_BOX: String = "TextSize%d"
## Table pace choices under Display, as string-key suffixes, slowest first.
const PACES: Array[String] = ["slow", "standard", "fast"]
## Setting key for the table pace.
const PACE_SETTING: String = "table_pace"
## Node name template of each pace's box, filled with its index.
const PACE_BOX: String = "TablePace%d"
## Font size of a setting's name at the standard text size.
const NAME_SIZE: int = 26
## Minimum width of the setting-name column; it grows to the widest name so every control
## starts at the same edge.
const NAME_WIDTH: float = 200.0
## Gap between the sheet's rows at each text size; smaller at larger sizes so the sheet fits.
const ROW_GAPS: Array[int] = [18, 14, 6]
## Horizontal gap between toggles, which flow two to a line where they fit.
const TOGGLE_GAP: int = 28
## Node name of the button that opens the Controls page.
const CONTROLS_BUTTON: String = "OpenControls"
## Node name of the button that opens the Window page.
const WINDOW_BUTTON: String = "OpenWindow"
## Sheet width in pixels.
const WIDTH: float = 760.0


## Builds the sheet. With `at_table`, a note under the text sizes says the table applies a new
## size at the next deal. With both callables valid, the sheet ends in buttons that call them.
static func build(
	at_table: bool = false,
	open_controls: Callable = Callable(),
	open_window: Callable = Callable(),
) -> Control:
	var sheet: VBoxContainer = ScreenKit.card(Vector2(WIDTH, 0))
	sheet.add_theme_constant_override("separation", ROW_GAPS[TextSize.level()])
	var keys: Array[String] = []
	keys.append_array(VOLUMES)
	keys.append_array(DISPLAY_SLIDERS)
	keys.append_array([TextSize.SETTING, PACE_SETTING])
	var label_width: float = name_width(keys)
	sheet.add_child(ScreenKit.eyebrow(TranslationServer.translate("settings.audio")))
	for key: String in VOLUMES:
		sheet.add_child(_slider(key, label_width))
	sheet.add_child(ScreenKit.eyebrow(TranslationServer.translate("settings.display")))
	for key: String in DISPLAY_SLIDERS:
		sheet.add_child(_slider(key, label_width))
	sheet.add_child(_text_sizes(label_width, at_table))
	sheet.add_child(choices(PACE_SETTING, label_width, "settings.table_pace.", PACES, PACE_BOX))
	var toggles: HFlowContainer = HFlowContainer.new()
	toggles.add_theme_constant_override("h_separation", TOGGLE_GAP)
	toggles.add_theme_constant_override("v_separation", ROW_GAPS[TextSize.level()])
	for key: String in TOGGLES:
		toggles.add_child(toggle(key))
	sheet.add_child(toggles)
	if open_controls.is_valid() and open_window.is_valid():
		sheet.add_child(ScreenKit.row(pages(open_controls, open_window)))
	return ScreenKit.card_panel(sheet)


## The Controls and Window buttons, calling `open_controls` and `open_window`.
static func pages(open_controls: Callable, open_window: Callable) -> Array[Control]:
	var controls: Button = ScreenKit.button(
		TranslationServer.translate("controls.open"), CommonsTheme.SECONDARY
	)
	controls.name = CONTROLS_BUTTON
	controls.pressed.connect(open_controls)
	var window: Button = ScreenKit.button(
		TranslationServer.translate("settings.window"), CommonsTheme.SECONDARY
	)
	window.name = WINDOW_BUTTON
	window.pressed.connect(open_window)
	return [controls, window]


## The Controls button under `root`, or null.
static func controls_button(root: Node) -> Button:
	return root.find_child(CONTROLS_BUTTON, true, false) as Button


## The Window button under `root`, or null.
static func window_button(root: Node) -> Button:
	return root.find_child(WINDOW_BUTTON, true, false) as Button


## A check box bound to the boolean setting `key`.
static func toggle(key: String) -> CheckBox:
	var box: CheckBox = CheckBox.new()
	box.text = TranslationServer.translate("settings." + key)
	box.button_pressed = bool(Settings.value(key))
	box.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	return box


## A row of boxes for `key`, one per entry of `ends` in order, labelled by `prefix + end`.
static func choices(
	key: String, label_width: float, prefix: String, ends: Array[String], box_name: String
) -> SettingChoices:
	var words_by_value: Dictionary[int, String] = {}
	for value: int in ends.size():
		words_by_value[value] = TranslationServer.translate(prefix + ends[value])
	return SettingChoices.new(key, name_label(key, label_width), words_by_value, box_name)


## A named slider from 0 to 1 bound to the setting `key`.
static func _slider(key: String, label_width: float) -> HBoxContainer:
	var slider: HSlider = HSlider.new()
	slider.custom_minimum_size = Vector2(420, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(Settings.value(key))
	slider.value_changed.connect(func(value: float) -> void: Settings.set_value(key, value))
	return ScreenKit.row([name_label(key, label_width), slider])


## The text size row. At the table, a note under the boxes says when a new size applies.
static func _text_sizes(label_width: float, at_table: bool) -> Control:
	assert(TEXT_SIZES.size() == TextSize.count(), "A text size has no name")
	var boxes: SettingChoices = choices(
		TextSize.SETTING, label_width, "settings.text_size.", TEXT_SIZES, TEXT_SIZE_BOX
	)
	if not at_table:
		return boxes
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	block.add_child(boxes)
	var note: Label = ScreenKit.styled(
		TranslationServer.translate("settings.text_size.table"), CommonsTheme.CAPTION
	)
	var indent: MarginContainer = MarginContainer.new()
	indent.add_theme_constant_override("margin_left", int(label_width) + ScreenKit.STYLE.gap)
	indent.add_child(note)
	block.add_child(indent)
	return block


## The box for the chosen text size under `root`.
static func chosen_text_size(root: Node) -> CheckBox:
	return root.find_child(TEXT_SIZE_BOX % TextSize.level(), true, false) as CheckBox


## Rebuilds the current screen after a text size change, keeping the back stack. Skipped at
## the table, which would lose its mid-round state (hand sort, pending Need, reading, queued
## plays), and during the arrival; both pick up the size when next built.
static func rebuild_screen(app: App) -> void:
	if app.arrival.is_running() or app.switcher.current_id() == ScreenId.TABLE:
		return
	app.reopen()


## A single-line label with the setting's name, `label_width` pixels wide.
static func name_label(key: String, label_width: float) -> Label:
	var label: Label = ScreenKit.styled(
		TranslationServer.translate("settings." + key), CommonsTheme.TITLE
	)
	label.add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = Vector2(label_width, 0)
	return label


## Width of the name column: the widest name of `keys` at the chosen text size, at least
## NAME_WIDTH.
static func name_width(keys: Array[String]) -> float:
	var widest: float = NAME_WIDTH
	for key: String in keys:
		var text: String = TranslationServer.translate("settings." + key)
		var text_size: Vector2 = CommonsTheme.BOLD.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, TextSize.px(NAME_SIZE)
		)
		widest = maxf(widest, ceilf(text_size.x))
	return widest
