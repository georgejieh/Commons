class_name DirectivePaper
extends RefCounted
## One Directive's typed document on its clipboard (ADR 0021, ADR 0044): its name, its
## price on a tag, and a line per hand type it raises giving the Rate now and after. Its
## words are print in a board of a fixed width (ADR 0034, rule 5), so each document is set
## down as far as it needs and no further, never under Standard.

## The least width of a document's board, in pixels.
const WIDTH: float = 540.0
## The size of a Directive's name, at Standard text.
const NAME_SIZE: int = 26
## The size of a Rate line, at Standard text.
const LINE_SIZE: int = 18
## The size of the price tag's words, at Standard.
const TAG_SIZE: int = CommonsTheme.STYLE.button_size
## Between a Directive's name and its price tag, whose string reaches toward it.
const TAG_GAP: int = 28

## The clipboard.
var panel: PanelContainer = RoomKit.clipboard()
## The Directive's name.
var title: Label
## Its price tag.
var buy: Button = RoomKit.tag_button()
## Its Rate lines.
var lines: Array[Label] = []

var _heading: HBoxContainer


## The document of directive_id, whose Rates are read from controller.
func _init(controller: RunController, directive_id: String) -> void:
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	var sheet: VBoxContainer = VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 6)
	panel.add_child(sheet)
	var named: VBoxContainer = VBoxContainer.new()
	named.add_theme_constant_override("separation", 0)
	named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	named.add_child(ScreenKit.eyebrow(TranslationServer.translate(DirectiveSheet.EYEBROW)))
	title = ScreenKit.label(controller.texts.directive_name(directive_id), NAME_SIZE)
	title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	named.add_child(title)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_heading = ScreenKit.row([named, buy], TAG_GAP)
	sheet.add_child(_heading)
	sheet.add_child(HSeparator.new())
	for type: int in controller.items.directive_types(directive_id):
		var line: Label = ScreenKit.label(DirectiveSheet.rate_line(controller, type), LINE_SIZE)
		line.add_theme_font_override("font", ScreenKit.TYPEWRITER)
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		sheet.add_child(line)
		lines.append(line)


## Sets the words at the chosen size, then what is too wide for a board wide pixels across
## down as far as it takes: the Rate lines by their own width, then the name, and only
## then the price tag, by theirs.
func fit_across(wide: float) -> void:
	var inset: Vector4 = RoomKit.ROOM.clipboard_inset
	var room: float = wide - inset.x - inset.z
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
	# The name gives way first, so the price tag keeps the size of every large tag.
	while not bool(heading_fits.call()):
		if not RoomKit.step_down([title], NAME_SIZE) and not RoomKit.step_down([buy], TAG_SIZE):
			break


## The Rate lines, as words to be set.
func rates() -> Array[Control]:
	var words: Array[Control] = []
	words.assign(lines)
	return words
