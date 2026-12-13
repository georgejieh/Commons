class_name CreditsScreen
extends Control
## Credits page opened from the title: licences, art and sound sources, fonts, components
## and the engine's notices, on one scrolling sheet. Back and Escape return to the title.
## The records are copied into data/credits/credits.json by tools/write_credits.py.

## The credits data, written by tools/write_credits.py.
const CREDITS: JSON = preload("res://data/credits/credits.json")
## Width of the paper sheet, in pixels.
const WIDTH: float = 1180.0
## Size of a section heading at standard text.
const HEADING_SIZE: int = 30
## Size of a section's body text at standard text.
const BODY_SIZE: int = 24
## Size of licence text, which keeps its own line breaks and uses the typewriter font.
const NOTICE_SIZE: int = 18

var _app: App = null
var _scroll: ProseScroll = null
var _back: Button = null
## True until the scroll has taken the focus it takes once it can scroll.
var _fresh: bool = true


## Builds the sheet for `app` from the credits data and the engine's own licence and notices.
func open(app: App) -> void:
	_app = app
	_fresh = true
	var column: VBoxContainer = ScreenKit.page(self)
	column.add_child(ScreenKit.header(tr("credits.eyebrow"), tr("credits.title")))
	var sheet: VBoxContainer = ScreenKit.card(Vector2(WIDTH, 0))
	var panel: Control = ScreenKit.card_panel(sheet)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = ProseScroll.new(_text())
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ScrollFade.over(_scroll)
	_scroll.get_v_scroll_bar().changed.connect(_offer_focus)
	sheet.add_child(_scroll)
	column.add_child(panel)
	_back = ScreenKit.button(tr("settings.back"), CommonsTheme.PRIMARY)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(func() -> void: _app.back())
	column.add_child(_back)
	ScreenKit.reveal(column)
	_back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if ScreenKit.take_cancel(self, event):
		_app.back()


## The scroll holding the sheet, for tests and the playtest.
func scroll() -> ProseScroll:
	return _scroll


## The Back button, for tests and the playtest.
func back_button() -> Button:
	return _back


## Once there is something to scroll, moves focus from Back to the scroll so up and down read
## at once; down past the end reaches Back again.
func _offer_focus() -> void:
	if _fresh and _back != null and _scroll.can_scroll() and _back.has_focus():
		_fresh = false
		_scroll.grab_focus()


func _text() -> VBoxContainer:
	var data: Dictionary = CREDITS.data
	var text: VBoxContainer = VBoxContainer.new()
	text.add_theme_constant_override("separation", 14)
	text.add_child(_body(tr("credits.game")))
	_section(text, tr("credits.licence"))
	text.add_child(_notice(str(data["licence"])))
	_section(text, tr("credits.pictures"))
	for picture: Dictionary in data["pictures"]:
		text.add_child(_body(tr("credits.pictures.line").format(picture)))
	_section(text, tr("credits.sounds"))
	var sounds: Dictionary = data["sounds"]
	text.add_child(_body(tr("credits.sounds.made").format({"count": sounds["made"]})))
	for source: Dictionary in sounds["credited"]:
		var work_list: String = ", ".join(PackedStringArray(source["works"]))
		var line_fields: Dictionary = source.duplicate()
		line_fields["works"] = work_list
		text.add_child(_body(tr("credits.sounds.line").format(line_fields)))
	_section(text, tr("credits.type"))
	for font: Dictionary in data["fonts"]:
		text.add_child(_body(tr("credits.type.line").format(font)))
		var path: String = "res://" + str(font["file"])
		text.add_child(_notice(FileAccess.get_file_as_string(path).strip_edges()))
	_section(text, tr("credits.built"))
	for component: Dictionary in data["components"]:
		text.add_child(_body(tr("credits.built.line").format(component)))
	_engine(text)
	return text


## Adds the engine's licence, each component with its owners and licence, and the text of each
## licence used, all as the engine reports them.
func _engine(text: VBoxContainer) -> void:
	_section(text, tr("credits.engine"))
	text.add_child(_body(tr("credits.engine.line")))
	text.add_child(_notice(Engine.get_license_text().strip_edges()))
	var licence_of: String = tr("credits.engine.licence_of")
	for component: Dictionary in Engine.get_copyright_info():
		var lines: PackedStringArray = [str(component["name"])]
		for part: Dictionary in component["parts"]:
			lines.append("\n".join(PackedStringArray(part["copyright"])))
			lines.append(licence_of.format({"licence": part["license"]}))
		text.add_child(_notice("\n".join(lines)))
	var licences: Dictionary = Engine.get_license_info()
	for licence: String in licences:
		text.add_child(_notice("%s\n\n%s" % [licence, str(licences[licence]).strip_edges()]))


func _section(text: VBoxContainer, heading: String) -> void:
	var label: Label = ScreenKit.label(heading, HEADING_SIZE, ScreenKit.INK)
	label.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	text.add_child(label)


func _body(words: String) -> Label:
	var label: Label = ScreenKit.label(words, BODY_SIZE, ScreenKit.INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _notice(words: String) -> Label:
	var label: Label = ScreenKit.label(words, NOTICE_SIZE, ScreenKit.INK)
	label.add_theme_font_override("font", ScreenKit.TYPEWRITER)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
