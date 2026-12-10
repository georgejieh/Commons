class_name Keywords
extends RefCounted
## The game's own words, marked wherever rules text names them. Each prints underlined
## in ink, like a link, and explains itself on hover, so rules text stays short. The
## scoring words keep their own inks. Words and meanings come from the string table.

## Every keyword ID, in glossary order.
const TERMS: PackedStringArray = [
	"grain",
	"rate",
	"zeal",
	"commons",
	"landlord",
	"peasant",
	"kitty",
	"kicker",
	"bomb",
	"rocket",
	"stamp",
	"model",
	"sheaf",
	"pennant",
	"surplus",
	"quota",
	"coupon",
	"norm",
	"audit",
	"resentment",
	"denunciation",
	"famine",
]
## Scoring words print in their own inks: Grain in wheat ochre, Rate in indigo, Zeal
## in stamp vermilion, the Commons in ration green. Every other keyword uses LINK.
const INKS: Dictionary[String, String] = {
	"grain": "8a5a12",
	"rate": "5b3f8a",
	"zeal": "b02a17",
	"commons": "3f6338",
}
## The ink, as a hex colour, of every keyword that has none in INKS.
const LINK: String = "2b4a6b"
## Between meanings that stand side by side on a slip wider than a tooltip, in pixels.
const MEANING_GAP: int = 28
## The type size of a tooltip, at Standard text.
const SLIP_SIZE: int = 20
## The most characters in a line of a tooltip wrapped for the engine's own tooltips.
const WRAP_COLUMNS: int = 52
## The scoring numbers the marks' meanings quote, so a meaning never disagrees with data.
const SCORING: ScoreParams = preload("res://data/scoring/default_scoring.tres")

static var _patterns: Dictionary[String, RegEx] = {}


## text with its brackets escaped, so BBCode shows it as written.
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


## text as BBCode with every keyword underlined, colored and made a link named by its
## ID, which KeywordText explains on hover. A keyword matches in any case and in the
## plural, and prints as it was written. Keywords in skip print as plain words, so a
## keyword's own meaning never links to itself.
static func mark(text: String, skip: PackedStringArray = []) -> String:
	var marked: String = Keywords.escape(text)
	# Two passes, so a keyword's ID inside a link already made is never marked.
	for index: int in TERMS.size():
		if not skip.has(TERMS[index]):
			marked = _pattern(TERMS[index]).sub(marked, "\u0001%d\u0002$0\u0003" % index, true)
	for index: int in TERMS.size():
		var id: String = TERMS[index]
		var open: String = "[url=%s][color=#%s][u]" % [id, INKS.get(id, LINK)]
		marked = marked.replace("\u0001%d\u0002" % index, open)
	return marked.replace("\u0003", "[/u][/color][/url]")


## The keywords text names, in glossary order.
static func found(text: String) -> PackedStringArray:
	var ids: PackedStringArray = []
	for id: String in TERMS:
		if _pattern(id).search(text) != null:
			ids.append(id)
	return ids


## The text of a keyword's meaning, with the scoring numbers it quotes filled in from data.
static func meaning(id: String) -> String:
	var values: Dictionary[String, Variant] = {
		"sheaf_grain": SCORING.sheaf_grain,
		"pennant_zeal": Strings.factor(SCORING.pennant_zeal),
		"surplus_coupons": SCORING.surplus_coupons,
		"surplus_most": SCORING.surplus_round_most,
	}
	return TranslationServer.translate("keyword.%s.text" % id).format(values)


## The meaning of every keyword text names, one per line, for a plain tooltip.
static func tip(text: String) -> String:
	return glossary(found(text))


## The meanings of these keywords, one per line, wrapped for a plain tooltip unless
## the label showing them wraps by itself.
static func glossary(ids: PackedStringArray, wrap_lines: bool = true) -> String:
	var lines: PackedStringArray = []
	for id: String in ids:
		lines.append(wrapped(meaning(id)) if wrap_lines else meaning(id))
	return "\n".join(lines)


## text broken into lines of at most WRAP_COLUMNS characters, for the engine's own
## tooltips, which never wrap.
static func wrapped(text: String) -> String:
	var lines: PackedStringArray = []
	for paragraph: String in text.split("\n"):
		var line: String = ""
		for word: String in paragraph.split(" "):
			if not line.is_empty() and line.length() + word.length() + 1 > WRAP_COLUMNS:
				lines.append(line)
				line = word
			else:
				line = word if line.is_empty() else line + " " + word
		lines.append(line)
	return "\n".join(lines)


## The width every slip and tooltip wraps its words at, in pixels (UiStyle.tip_width).
static func slip_width() -> float:
	return ScreenKit.STYLE.tip_width


## A tooltip's contents: an optional title, the text with its keywords marked, then
## what each keyword means in smaller type. It wraps, so a long rule never runs off
## the screen; wide is the width it wraps at, slip_width() when it is less. Wider than a
## tooltip, the meanings stand side by side where they fit, so a wide slip is no taller
## than it must be, and the slip is no wider than its longest line, so a short rule gets a
## short slip.
static func slip(text: String, title: String = "", wide: float = 0.0) -> Control:
	var least: float = slip_width()
	wide = maxf(wide, least)
	var body: RichTextLabel = _slip_text(mark(text), SLIP_SIZE, ScreenKit.INK, wide)
	var words: PackedStringArray = found(text)
	if wide > least:
		wide = clampf(_unwrapped(body, text, words), least, wide)
		body.custom_minimum_size.x = wide
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(wide, 0)
	box.add_theme_constant_override("separation", 6)
	if not title.is_empty():
		var head: Label = Label.new()
		head.text = title
		head.add_theme_font_size_override("font_size", TextSize.px(SLIP_SIZE + 4))
		head.add_theme_color_override("font_color", ScreenKit.INK)
		box.add_child(head)
	box.add_child(body)
	if words.is_empty():
		return box
	box.add_child(HSeparator.new())
	var meanings: Container = box
	if wide > least:
		meanings = HFlowContainer.new()
		meanings.add_theme_constant_override("h_separation", MEANING_GAP)
		meanings.add_theme_constant_override("v_separation", box.get_theme_constant("separation"))
		box.add_child(meanings)
	for id: String in words:
		var said: RichTextLabel = _slip_text(
			Keywords.escape(meaning(id)), SLIP_SIZE - 4, ScreenKit.FAINT_INK, wide
		)
		if meanings != box:
			# As wide as its words, up to the slip's width, where it wraps on a row of its own.
			said.custom_minimum_size.x = minf(_run(said, meaning(id), SLIP_SIZE - 4), wide)
		meanings.add_child(said)
	return box


## How wide a slip's words run unwrapped: its longest line of text, or its meanings side
## by side.
static func _unwrapped(body: RichTextLabel, text: String, words: PackedStringArray) -> float:
	var longest: float = 0.0
	for line: String in text.split("\n"):
		longest = maxf(longest, _run(body, line, SLIP_SIZE))
	var row: float = -float(MEANING_GAP)
	for id: String in words:
		row += _run(body, meaning(id), SLIP_SIZE - 4) + MEANING_GAP
	return maxf(longest, row)


## The width of said on one line in a slip's label at font_size, with a pixel to spare.
static func _run(label: RichTextLabel, said: String, font_size: int) -> float:
	var font: Font = label.get_theme_font("normal_font")
	var px: int = TextSize.px(font_size)
	return ceilf(font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 1.0


static func _slip_text(bbcode: String, font_size: int, color: Color, wide: float) -> RichTextLabel:
	var made: RichTextLabel = RichTextLabel.new()
	made.bbcode_enabled = true
	made.fit_content = true
	made.scroll_active = false
	made.custom_minimum_size = Vector2(wide, 0)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.meta_underlined = false
	made.add_theme_font_size_override("normal_font_size", TextSize.px(font_size))
	made.add_theme_color_override("default_color", color)
	made.text = bbcode
	return made


## Matches the keyword's name as a whole word, in any case, with a plural ending.
static func _pattern(id: String) -> RegEx:
	if not _patterns.has(id):
		var word: String = TranslationServer.translate("keyword.%s.name" % id)
		_patterns[id] = RegEx.create_from_string("(?i)\\b%s(?:s|es)?\\b" % word)
	return _patterns[id]
