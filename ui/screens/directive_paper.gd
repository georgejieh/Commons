class_name DirectivePaper
extends RefCounted
## Clipboard document for one Directive: its name, a price tag, and a line per hand type it
## raises showing the Rate now and after.

## Minimum width of the document's board, in pixels.
const WIDTH: float = 540.0
## Font size of the Directive's name at the standard text size.
const NAME_SIZE: int = 26
## Font size of a Rate line at the standard text size.
const LINE_SIZE: int = 18
## Font size of the price tag at the standard text size.
const TAG_SIZE: int = CommonsTheme.STYLE.button_size
## Gap between the Directive's name and its price tag, in pixels.
const TAG_GAP: int = 28

## The clipboard panel.
var panel: PanelContainer = RoomKit.clipboard()
## The Directive's name.
var title: Label
## Button that shows the price and buys the Directive.
var buy: Button = RoomKit.tag_button()
## One label per Rate line.
var lines: Array[Label] = []

var _heading: HBoxContainer


## Builds the document for `directive_id`, reading Rates from `controller`.
func _init(controller: RunController, directive_id: String) -> void:
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	var sheet: VBoxContainer = VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 6)
	panel.add_child(sheet)
	var name_column: VBoxContainer = VBoxContainer.new()
	name_column.add_theme_constant_override("separation", 0)
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_column.add_child(ScreenKit.eyebrow(TranslationServer.translate(DirectiveSheet.EYEBROW)))
	title = ScreenKit.label(controller.texts.directive_name(directive_id), NAME_SIZE)
	title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_column.add_child(title)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_heading = ScreenKit.row([name_column, buy], TAG_GAP)
	sheet.add_child(_heading)
	sheet.add_child(HSeparator.new())
	for type: int in controller.items.directive_types(directive_id):
		var line: Label = ScreenKit.label(DirectiveSheet.rate_line(controller, type), LINE_SIZE)
		line.add_theme_font_override("font", ScreenKit.TYPEWRITER)
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		sheet.add_child(line)
		lines.append(line)


## Sets the text sizes, then shrinks what is wider than a board of `board_width` pixels:
## first the Rate lines, then the name, then the price tag.
func fit_across(board_width: float) -> void:
	var inset: Vector4 = RoomKit.ROOM.clipboard_inset
	var room: float = board_width - inset.x - inset.z
	RoomKit.set_words(rates(), LINE_SIZE)
	RoomKit.set_words([title], NAME_SIZE)
	RoomKit.set_words([buy], TAG_SIZE)
	var lines_fit: Callable = func() -> bool:
		return lines.all(
			func(line: Label) -> bool: return line.get_combined_minimum_size().x <= room
		)
	RoomKit.shrink_words(rates(), LINE_SIZE, lines_fit)
	var heading_fits: Callable = func() -> bool:
		return _heading.get_combined_minimum_size().x <= room
	# The name shrinks first so the price tag keeps the size shared by the other tags.
	while not bool(heading_fits.call()):
		if not RoomKit.step_down([title], NAME_SIZE) and not RoomKit.step_down([buy], TAG_SIZE):
			break


## The Rate lines as controls.
func rates() -> Array[Control]:
	var words: Array[Control] = []
	words.assign(lines)
	return words
