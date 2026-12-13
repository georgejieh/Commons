class_name KeywordSlip
extends PanelContainer
## Paper slip that shows one keyword's meaning (opened by KeywordTips). Keywords in the text
## explain themselves too, except this keyword and those already open, so chains end.

## Padding that keeps the text inside the paper's printed border (17 px) plus 13 px of margin.
const PADDING: int = 30

## Id of the keyword explained.
var id: String = ""
## The text control the slip was opened from.
var source: Control = null
## True while the pointer is on the word that opened this slip.
var word_held: bool = true
## Seconds since the pointer was last on the word, this slip or a slip opened from it.
var idle: float = 0.0
## Pointer position when the slip was requested.
var asked_at: Vector2 = Vector2.ZERO
## True once the slip has been positioned next to its word.
var placed: bool = false

var _rule: KeywordText = KeywordText.new()


func _init() -> void:
	add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	# Blocks hover on controls underneath while the pointer is on the slip.
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rule.custom_minimum_size = Vector2(Keywords.slip_width(), 0)
	_rule.add_theme_font_size_override("normal_font_size", TextSize.px(Keywords.SLIP_SIZE))
	_rule.add_theme_color_override("default_color", ScreenKit.INK)
	add_child(_rule)
	modulate.a = 0.0


## Shows the meaning of `keyword_id`. `chain` lists the keywords open under this slip,
## including itself; none of them is marked in the text.
func explain(keyword_id: String, chain: PackedStringArray) -> void:
	id = keyword_id
	_rule.chain = chain
	_rule.set_rule(Keywords.meaning(keyword_id), chain)


## The text shown, as BBCode, for tests.
func rule_text() -> String:
	return _rule.text


## The text control the slip shows its meaning in, for tests.
func rule() -> KeywordText:
	return _rule
