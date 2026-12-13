class_name BrigadeRoster
extends PanelContainer
## Roster of the brigade's founding families, pressed flat under the desk glass beneath the
## right seat once the roster dread has begun: every surname typed in two columns on worn paper.
## On a corrupted profile names leave as Famine rises, in a fixed order that skips around the
## sheet, each fading to a scraped patch of paper. Decoration only; it gives way to the rules
## slip when the column needs the room (TableColumns).

## Font size of a surname at the standard text size.
const NAME_SIZE: int = 16
## Padding inside the paper's printed border, in pixels.
const PADDING: int = 22
## Number of surname columns.
const COLUMNS: int = 2
## Gap between the columns, in pixels.
const COLUMN_GAP: int = 28
## Names leave in steps of this many positions down the list, so the gaps do not run down one
## column; it shares no factor with the number of families.
const VANISH_STEP: int = 5
## Colour of the stain left where a name was scraped off, at its darkest.
const SCRAPED: Color = Color(0.35, 0.24, 0.12, 0.16)
## A name's ink is reapplied only when it changes by more than this.
const INK_STEP: float = 0.01

var _names: Array[Label] = []
var _patches: Array[StyleBoxFlat] = []
## Each name's place in the order they leave.
var _order: PackedInt32Array = PackedInt32Array()
var _ink: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_child(ScreenKit.eyebrow(tr("dread.roster")))
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", COLUMN_GAP)
	column.add_child(grid)
	var families: Array[FamilyDef] = []
	families.assign(RunDefaults.VILLAGE.families)
	_order.resize(families.size())
	_ink.resize(families.size())
	for index: int in families.size():
		grid.add_child(_name_label(tr(families[index].name_key)))
		_order[posmod(index * VANISH_STEP, families.size())] = index
		_ink[index] = 1.0


## Fades names off the roster for the roster effect's `weight`. Does not allocate.
func show_weight(weight: float, tuning: DreadEffects) -> void:
	var gone_count: float = tuning.names_gone(weight, _names.size())
	var wear_level: float = BowlGrime.wear()
	for index: int in _names.size():
		var ink: float = 1.0 - clampf(gone_count - _order[index], 0.0, 1.0)
		var is_near_current: bool = absf(ink - _ink[index]) <= INK_STEP and ink > 0.0 and ink < 1.0
		if ink == _ink[index] or is_near_current:
			continue
		_ink[index] = ink
		var name_color: Color = BowlGrime.faded(ScreenKit.INK, wear_level)
		_names[index].add_theme_color_override("font_color", Color(name_color, ink))
		_patches[index].bg_color = Color(SCRAPED, SCRAPED.a * (1.0 - ink))


## Sets the surname font size to the largest that fits the roster within `max_height`, from
## the chosen text size down to the standard size, and returns the roster's resulting size.
func fit_into(max_height: float) -> Vector2:
	var fits: Callable = func(px: int) -> bool:
		_set_type(px)
		return get_combined_minimum_size().y <= max_height
	_set_type(TextSize.fit(NAME_SIZE, NAME_SIZE, fits))
	return get_combined_minimum_size()


## Number of names still at half their ink or more, for tests.
func names_left() -> int:
	var count: int = 0
	for ink: float in _ink:
		if ink >= 0.5:
			count += 1
	return count


## How many surnames the roster holds, for tests.
func name_count() -> int:
	return _names.size()


func _set_type(px: int) -> void:
	var type_px: int = maxi(px, TextSize.least(NAME_SIZE))
	for label: Label in _names:
		label.add_theme_font_size_override("font_size", type_px)


func _name_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", ScreenKit.TYPEWRITER)
	label.add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE))
	label.add_theme_color_override("font_color", BowlGrime.faded(ScreenKit.INK, BowlGrime.wear()))
	var patch: StyleBoxFlat = StyleBoxFlat.new()
	patch.bg_color = Color(SCRAPED, 0.0)
	label.add_theme_stylebox_override("normal", patch)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.append(label)
	_patches.append(patch)
	return label
