class_name RulesPages
extends RefCounted
## What the Rules booklet prints (ADR 0046), as blocks the booklet flows onto its pages:
## the hand types in three columns with their Rates and the rank order; how a round goes,
## every line of it true of core/ (bidding in Bidding and LandlordSeat, the deal in Dealer,
## the trick in RoundState and PlayComparator, the chains in RuleSet); and what is in play
## now with the scoring words. Set in one measure, one body size and one heading size.

## The keywords the booklet spells out; the rest explain themselves on hover.
const WORDS: PackedStringArray = ["grain", "rate", "zeal", "commons", "kitty", "kicker"]
## How a round goes, line by line, in the order it is played.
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
	"rules.round.ranks",
	"rules.round.chains",
	"rules.round.bombs",
	"rules.round.end",
]

var _desk: DeskTop = TableDesk.DESK
## How wide the booklet's lines run.
var _measure: float


func _init(measure: float) -> void:
	_measure = measure


## A heading, in the booklet's one heading size.
func heading(text: String) -> Label:
	var made: Label = ScreenKit.label(text, _desk.heading_size)
	made.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	made.custom_minimum_size.x = _measure
	return made


## A paragraph of body, in the booklet's one body size and leading.
func body(text: String, font: Font = null) -> Label:
	var made: Label = ScreenKit.label(text, _desk.body_size)
	if font != null:
		made.add_theme_font_override("font", font)
	made.add_theme_constant_override("line_spacing", _desk.leading)
	made.custom_minimum_size.x = _measure
	return made


## The hand types, a row each: its name, an example and its Rate. rates is filled with
## each type's Rate label, by Pattern.Type. The rank order follows.
func types(rate_of: Callable, rates: Dictionary[int, Label], order: Label) -> Array[Control]:
	var made: Array[Control] = [heading(tr("cheat.title"))]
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
		made.append(_row([name_label, example, rate] as Array[Label]))
	_set_columns(names, examples, rate_labels)
	order.add_theme_font_size_override("font_size", TextSize.px(_desk.body_size))
	order.add_theme_color_override("font_color", ScreenKit.INK)
	order.add_theme_constant_override("line_spacing", _desk.leading)
	order.custom_minimum_size.x = _measure
	made.append(order)
	return made


## Gives the three columns their widths: the names and the Rates as wide as their widest,
## the examples the rest, wrapping there if they must.
func _set_columns(names: Array[Label], examples: Array[Label], rates: Array[Label]) -> void:
	var name_wide: float = _widest(names)
	var rate_wide: float = _widest(rates)
	var rest: float = _measure - name_wide - rate_wide - _desk.column_gap * 2.0
	for index: int in names.size():
		names[index].custom_minimum_size.x = name_wide
		names[index].autowrap_mode = TextServer.AUTOWRAP_OFF
		examples[index].custom_minimum_size.x = maxf(rest, 0.0)
		rates[index].custom_minimum_size.x = rate_wide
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
		var line: Vector2 = font.get_string_size(
			label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		widest = maxf(widest, ceilf(line.x))
	return widest


## How a round goes, with the chains' lengths as the player's rules have them.
func round_lines(rules: RuleSet) -> Array[Control]:
	var made: Array[Control] = [heading(tr("rules.round.title"))]
	for key: String in ROUND:
		var text: String = tr(key)
		if key == "rules.round.chains":
			text = (
				text
				. format(
					{
						"straight": rules.min_straight_length(),
						"pairs": rules.min_pair_chain_length(),
						"trios": rules.min_airplane_length(),
						"top": tr(CardView.RANK_KEYS[rules.last_chain_rank()]),
					}
				)
			)
		made.append(body(text))
	return made


## What is in play now, a paragraph a rule, the wild ranks while one is in force, and the
## scoring words.
func in_play(active: PackedStringArray, wild: Label) -> Array[Control]:
	var made: Array[Control] = [heading(tr("cheat.active"))]
	for line: String in active:
		made.append(body(line))
	if not wild.text.is_empty():
		made.append(heading(tr("cheat.wild")))
		for line: String in wild.text.split("\n"):
			made.append(body(line))
	made.append(heading(tr("cheat.keywords")))
	for line: String in Keywords.glossary(WORDS, false).split("\n"):
		if not line.strip_edges().is_empty():
			made.append(body(line))
	return made


## The ranks' glyphs, lowest first, in the order rank_map gives them.
static func rank_order(rank_map: PackedByteArray) -> PackedStringArray:
	var ranks: Array[int] = []
	for rank: int in Ranks.COUNT:
		ranks.append(rank)
	ranks.sort_custom(func(a: int, b: int) -> bool: return rank_map[a] < rank_map[b])
	var glyphs: PackedStringArray = []
	for rank: int in ranks:
		glyphs.append(TranslationServer.translate(CardView.RANK_KEYS[rank]))
	return glyphs
