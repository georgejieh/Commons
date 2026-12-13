class_name RulesPages
extends RefCounted
## Builds the content of the Rules booklet as groups of controls that the booklet flows onto
## its pages: hand types, rank order, how a round goes, rules in play and scoring words.
## All text uses one line width, one body size and one heading size.

## The keywords the booklet explains; other keywords are explained on hover.
const WORDS: PackedStringArray = ["grain", "rate", "zeal", "commons", "audit", "kitty", "kicker"]
## String keys for the ranks, chains, Bomb and Rocket text shown beside the hand types.
const RANKS: PackedStringArray = ["rules.round.ranks", "rules.round.chains", "rules.round.bombs"]
## String keys for how a round goes, in play order. RANKS are shown beside the hand types.
const ROUND: PackedStringArray = [
	"rules.round.changes",
	"rules.round.deal",
	"rules.round.bid",
	"rules.round.redeal",
	"rules.round.keep",
	"rules.round.landlord",
	"rules.round.follow",
	"rules.round.pass",
	"rules.round.trick",
	"rules.round.end",
	"rules.round.stakes",
]

## A space that does not break across lines.
const NBSP: String = "\u00a0"

var _desk: DeskTop = TableDesk.DESK
## Line width of the booklet's text.
var _measure: float


func _init(measure: float) -> void:
	_measure = measure


## Returns a heading label at the booklet's heading size.
func heading(text: String) -> Label:
	var heading_label: Label = ScreenKit.label(text, _desk.heading_size)
	heading_label.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	heading_label.custom_minimum_size.x = _measure
	heading_label.set_meta(BookletFlow.HEADING, true)
	return heading_label


## Returns a body paragraph label at the booklet's body size and line spacing.
func body(text: String, font: Font = null) -> Label:
	var body_label: Label = ScreenKit.label(text, _desk.body_size)
	if font != null:
		body_label.add_theme_font_override("font", font)
	body_label.add_theme_constant_override("line_spacing", _desk.leading)
	body_label.custom_minimum_size.x = _measure
	return body_label


## Returns a heading and one row per hand type (name, example, Rate). Fills `rates` with
## each type's Rate label, keyed by Pattern.Type.
func types(rate_of: Callable, rates: Dictionary[int, Label]) -> Array[Control]:
	var blocks: Array[Control] = [heading(tr("cheat.title"))]
	var names: Array[Label] = []
	var examples: Array[Label] = []
	var rate_labels: Array[Label] = []
	for type: Pattern.Type in ReadingText.hand_types():
		var key: String = ReadingText.type_key(type)
		var name_label: Label = body(tr("pattern." + key), ScreenKit.DISPLAY_BOLD)
		var example: Label = body(tr("cheat.example." + key), ScreenKit.TYPEWRITER)
		var rate: Label = body(rate_of.call(type))
		rate.add_theme_color_override("font_color", Color(Keywords.INKS["rate"]))
		rates[type] = rate
		rate_labels.append(rate)
		names.append(name_label)
		examples.append(example)
		blocks.append(_row([name_label, example, rate] as Array[Label]))
	_set_columns(names, examples, rate_labels)
	return blocks


## Returns the rank order label, then paragraphs on ranks, chains (with the minimum lengths
## from `rules`), the Bomb and the Rocket.
func ranks(order: Label, rules: RuleSet) -> Array[Control]:
	order.add_theme_font_size_override("font_size", TextSize.px(_desk.body_size))
	order.add_theme_color_override("font_color", ScreenKit.INK)
	order.add_theme_constant_override("line_spacing", _desk.leading)
	order.custom_minimum_size.x = _measure
	var blocks: Array[Control] = [order]
	for key: String in RANKS:
		blocks.append(body(_rule_text(key, rules)))
	return blocks


## Sets column widths: the name and Rate columns fit their widest label, the example
## column takes the remaining width and wraps.
func _set_columns(names: Array[Label], examples: Array[Label], rates: Array[Label]) -> void:
	var name_width: float = _widest(names)
	var rate_width: float = _widest(rates)
	var examples_width: float = _measure - name_width - rate_width - _desk.column_gap * 2.0
	for index: int in names.size():
		names[index].custom_minimum_size.x = name_width
		names[index].autowrap_mode = TextServer.AUTOWRAP_OFF
		examples[index].custom_minimum_size.x = maxf(examples_width, 0.0)
		rates[index].custom_minimum_size.x = rate_width
		rates[index].autowrap_mode = TextServer.AUTOWRAP_OFF


func _row(cells: Array[Label]) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(_desk.column_gap))
	for cell: Label in cells:
		row.add_child(cell)
	return row


func _widest(labels: Array[Label]) -> float:
	var widest: float = 0.0
	for label: Label in labels:
		var font: Font = label.get_theme_font("font")
		var font_size: int = label.get_theme_font_size("font_size")
		var text_size: Vector2 = font.get_string_size(
			label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		widest = maxf(widest, ceilf(text_size.x))
	return widest


## Returns a heading and one paragraph per step of a round.
func round_lines(rules: RuleSet) -> Array[Control]:
	var blocks: Array[Control] = [heading(tr("rules.round.title"))]
	for key: String in ROUND:
		blocks.append(body(_rule_text(key, rules)))
	return blocks


## Returns the text for a rule key, filling in chain lengths from `rules` and the losers'
## share from the scoring parameters.
func _rule_text(key: String, rules: RuleSet) -> String:
	if key == "rules.round.stakes":
		return tr(key).format({"percent": Scorer.DEFAULT_PARAMS.loser_pays_percent})
	if key != "rules.round.chains":
		return tr(key)
	return (
		tr(key)
		. format(
			{
				"straight": rules.min_straight_length(),
				"pairs": rules.min_pair_chain_length(),
				"trios": rules.min_airplane_length(),
				"top": tr(CardView.RANK_KEYS[rules.last_chain_rank()]),
			}
		)
	)


## Returns a paragraph per active rule, plus the wild ranks section when `wild` has text.
func in_play(active: PackedStringArray, wild: Label) -> Array[Control]:
	var blocks: Array[Control] = [heading(tr("cheat.active"))]
	for line: String in active:
		blocks.append(body(line))
	if not wild.text.is_empty():
		blocks.append(heading(tr("cheat.wild")))
		for line: String in wild.text.split("\n"):
			blocks.append(body(line))
	return blocks


## Returns a heading and one paragraph per scoring keyword.
func scoring() -> Array[Control]:
	var blocks: Array[Control] = [heading(tr("cheat.keywords"))]
	for line: String in Keywords.glossary(WORDS, false).split("\n"):
		if not line.strip_edges().is_empty():
			blocks.append(body(line))
	return blocks


## Returns the ranks lowest first, joined by "<". The last two are joined with non-breaking
## spaces so the top rank never wraps alone.
static func order_line(rank_map: PackedByteArray) -> String:
	var glyphs: PackedStringArray = rank_order(rank_map)
	var last: String = glyphs[glyphs.size() - 1]
	glyphs.resize(glyphs.size() - 1)
	return " < ".join(glyphs) + NBSP + "<" + NBSP + last


## Returns the rank glyphs ordered lowest first by `rank_map`.
static func rank_order(rank_map: PackedByteArray) -> PackedStringArray:
	var order: Array[int] = []
	for rank: int in Ranks.COUNT:
		order.append(rank)
	order.sort_custom(func(a: int, b: int) -> bool: return rank_map[a] < rank_map[b])
	var glyphs: PackedStringArray = []
	for rank: int in order:
		glyphs.append(TranslationServer.translate(CardView.RANK_KEYS[rank]))
	return glyphs
