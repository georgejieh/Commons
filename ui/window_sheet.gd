class_name WindowSheet
extends RefCounted
## The Window page's sheet with window mode, size and vertical sync rows. A size can be
## picked only in windowed mode, and only sizes that fit the screen are offered.

## String-key suffixes of the window modes, in DisplayWindow.MODES order.
const MODES: Array[String] = ["windowed", "borderless", "exclusive"]
## Node name template of each window mode's box, filled with its index.
const MODE_BOX: String = "WindowMode%d"
## Node name template of each window size's box, filled with its index.
const SIZE_BOX: String = "WindowSize%d"


## Builds the sheet.
static func build() -> Control:
	assert(MODES.size() == DisplayWindow.MODES.size(), "A window mode has no name")
	var sheet: VBoxContainer = ScreenKit.card(Vector2(SettingsPanel.WIDTH, 0))
	sheet.add_theme_constant_override("separation", SettingsPanel.ROW_GAPS[TextSize.level()])
	var keys: Array[String] = [DisplayWindow.MODE, DisplayWindow.SIZE]
	var names: float = SettingsPanel.name_width(keys)
	sheet.add_child(ScreenKit.eyebrow(TranslationServer.translate("settings.window")))
	sheet.add_child(
		SettingsPanel.choices(DisplayWindow.MODE, names, "settings.window_mode.", MODES, MODE_BOX)
	)
	sheet.add_child(_sizes(names))
	sheet.add_child(SettingsPanel.toggle(DisplayWindow.VSYNC))
	return ScreenKit.card_panel(sheet)


## The box for the chosen window mode under `root`.
static func chosen_mode(root: Node) -> CheckBox:
	return root.find_child(MODE_BOX % DisplayWindow.mode_chosen(), true, false) as CheckBox


static func _sizes(names: float) -> SettingChoices:
	var choices: Dictionary[int, String] = {}
	var words: String = TranslationServer.translate("settings.window_size.choice")
	for index: int in DisplayWindow.offered(DisplayWindow.usable_screen()):
		var size: Vector2i = DisplayWindow.PARAMS.window_sizes[index]
		choices[index] = words.format({"width": size.x, "height": size.y})
	var label: Label = SettingsPanel.name_label(DisplayWindow.SIZE, names)
	return SettingChoices.new(DisplayWindow.SIZE, label, choices, SIZE_BOX, _windowed)


static func _windowed() -> bool:
	return DisplayWindow.mode_chosen() == DisplayWindow.WINDOWED
