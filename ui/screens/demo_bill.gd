class_name DemoBill
extends AgedSheet
## The demo's handbill on the title (ADR 0045): a small sheet of the village's card stock
## pasted in the poster's sky, over the banner's left end, only when the game runs as the
## one-Year demo. It says so in the state's own voice, a heading and one line, printed in
## ink on the paper with no halo, at sizes the text size sets. It is a sheet as every
## sheet is, foxed and thumbed at stage 0 and worse at every stage (AgedSheet), and is
## pasted a little off level. It is not a control: it takes no focus and no press.

## Where it is pasted and how it is set.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")
## Which sheet it is, for its own foxing.
const WHICH: int = 41
## The paper left round its words, in pixels.
const MARGIN: int = 12
## The paper between its heading and its line, in pixels.
const BETWEEN: int = 2

var _heading: Label = ScreenKit.label(tr("title.demo.heading"), PAGE.bill_sizes.x)
var _line: Label = ScreenKit.label(tr("title.demo.line"), PAGE.bill_sizes.y)


func _init() -> void:
	super(0.0, WHICH)
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = ScreenKit.ink_theme()
	add_theme_stylebox_override("panel", ScreenKit.paper_style(MARGIN))
	column().add_theme_constant_override("separation", BETWEEN)
	for printed: Label in [_heading, _line] as Array[Label]:
		# Each stands on one line, and the sheet is as wide as the longer needs.
		printed.autowrap_mode = TextServer.AUTOWRAP_OFF
		column().add_child(printed)
	accessibility_name = "%s %s" % [_heading.text, _line.text]


## Pastes the bill with its top left corner at a point of its parent, as large as its
## words need, a little off level.
func paste(at: Vector2) -> void:
	size = get_combined_minimum_size()
	position = at
	pivot_offset = Vector2.ZERO
	rotation_degrees = PAGE.bill_lean
	queue_redraw()


## Its heading and its line, for tests.
func words() -> PackedStringArray:
	return [_heading.text, _line.text]


## The sizes its heading and its line are set at, for tests.
func words_px() -> Vector2i:
	return Vector2i(
		_heading.get_theme_font_size("font_size"), _line.get_theme_font_size("font_size")
	)


## Its four corners on the screen, as it is pasted, for tests.
func corners_on_screen() -> PackedVector2Array:
	var box: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	return get_global_transform() * box
