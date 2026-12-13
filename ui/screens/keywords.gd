class_name Keywords
extends RefCounted
## The game's keywords, marked wherever rules text names them. Each is underlined like a link
## and explains itself on hover. Words and meanings come from the string table.

## Every keyword id, in glossary order.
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
## Hex colour of the scoring keywords (Grain, Rate, Zeal, Commons); every other keyword uses
## LINK.
const INKS: Dictionary[String, String] = {
	"grain": "8a5a12",
	"rate": "5b3f8a",
	"zeal": "b02a17",
	"commons": "3f6338",
}
## Hex colour of every keyword that is not in INKS.
const LINK: String = "2b4a6b"
## Gap between meanings shown side by side on a wide slip, in pixels.
const MEANING_GAP: int = 28
## Font size of a tooltip at the standard text size.
const SLIP_SIZE: int = 20
## Maximum characters per line when wrapping text for the engine's tooltips.
const WRAP_COLUMNS: int = 52
## Scoring values quoted in keyword meanings, so the text always matches the data.
const SCORING: ScoreParams = preload("res://data/scoring/default_scoring.tres")

static var _patterns: Dictionary[String, RegEx] = {}


## `text` with brackets escaped so BBCode shows it literally.
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


## Returns `text` as BBCode with each keyword underlined, coloured and made a link named by
## its id. Matching ignores case and allows plurals. Keywords in `skip` stay plain.
static func mark(text: String, skip: PackedStringArray = []) -> String:
	var marked: String = Keywords.escape(text)
	# Two passes, so a keyword id inside an already created link is not marked again.
	for index: int in TERMS.size():
		if not skip.has(TERMS[index]):
			marked = _pattern(TERMS[index]).sub(marked, "\u0001%d\u0002$0\u0003" % index, true)
	for index: int in TERMS.size():
		var id: String = TERMS[index]
		var open_tags: String = "[url=%s][color=#%s][u]" % [id, INKS.get(id, LINK)]
		marked = marked.replace("\u0001%d\u0002" % index, open_tags)
	return marked.replace("\u0003", "[/u][/color][/url]")


## The ids of the keywords `text` names, in glossary order.
static func found(text: String) -> PackedStringArray:
	var ids: PackedStringArray = []
	for id: String in TERMS:
		if _pattern(id).search(text) != null:
			ids.append(id)
	return ids


## Meaning of keyword `id`, with scoring numbers filled in from data.
static func meaning(id: String) -> String:
	var values: Dictionary[String, Variant] = {
		"sheaf_grain": SCORING.sheaf_grain,
		"pennant_zeal": Strings.factor(SCORING.pennant_zeal),
		"surplus_coupons": SCORING.surplus_coupons,
		"surplus_most": SCORING.surplus_round_most,
	}
	return TranslationServer.translate("keyword.%s.text" % id).format(values)


## Meanings of every keyword in `text`, one per line, for a plain tooltip.
static func tip(text: String) -> String:
	return glossary(found(text))


## Meanings of the keywords `ids`, one per line; wrapped unless `wrap_lines` is false.
static func glossary(ids: PackedStringArray, wrap_lines: bool = true) -> String:
	var lines: PackedStringArray = []
	for id: String in ids:
		lines.append(wrapped(meaning(id)) if wrap_lines else meaning(id))
	return "\n".join(lines)


## `text` broken into lines of at most WRAP_COLUMNS characters, for the engine's tooltips.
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


## Width that slips and tooltips wrap at, in pixels.
static func slip_width() -> float:
	return ScreenKit.STYLE.tip_width


## Builds tooltip contents: an optional `title`, `text` with keywords marked, then each
## keyword's meaning in smaller type. It wraps at `wrap_width`, at least `slip_width()`.
## When wider than a tooltip the meanings sit side by side and the slip is no wider than its
## longest line.
static func slip(text: String, title: String = "", wrap_width: float = 0.0) -> Control:
	var min_width: float = slip_width()
	wrap_width = maxf(wrap_width, min_width)
	var body: RichTextLabel = _slip_text(mark(text), SLIP_SIZE, ScreenKit.INK, wrap_width)
	var words: PackedStringArray = found(text)
	if wrap_width > min_width:
		wrap_width = clampf(_unwrapped(body, text, words), min_width, wrap_width)
		body.custom_minimum_size.x = wrap_width
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(wrap_width, 0)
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
	if wrap_width > min_width:
		meanings = HFlowContainer.new()
		meanings.add_theme_constant_override("h_separation", MEANING_GAP)
		meanings.add_theme_constant_override("v_separation", box.get_theme_constant("separation"))
		box.add_child(meanings)
	for id: String in words:
		var meaning_label: RichTextLabel = _slip_text(
			Keywords.escape(meaning(id)), SLIP_SIZE - 4, ScreenKit.FAINT_INK, wrap_width
		)
		if meanings != box:
			# As wide as its text, up to the slip width; longer text wraps on its own row.
			meaning_label.custom_minimum_size.x = minf(
				_run(meaning_label, meaning(id), SLIP_SIZE - 4), wrap_width
			)
		meanings.add_child(meaning_label)
	return box


# Width of the slip's content unwrapped: its longest text line or its meanings side by side.
static func _unwrapped(body: RichTextLabel, text: String, words: PackedStringArray) -> float:
	var longest: float = 0.0
	for line: String in text.split("\n"):
		longest = maxf(longest, _run(body, line, SLIP_SIZE))
	var row: float = -float(MEANING_GAP)
	for id: String in words:
		row += _run(body, meaning(id), SLIP_SIZE - 4) + MEANING_GAP
	return maxf(longest, row)


# Width of `line_text` on one line in the slip's label at `font_size`, plus one pixel.
static func _run(label: RichTextLabel, line_text: String, font_size: int) -> float:
	var font: Font = label.get_theme_font("normal_font")
	var px: int = TextSize.px(font_size)
	return ceilf(font.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 1.0


static func _slip_text(bbcode: String, font_size: int, color: Color, width: float) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size = Vector2(width, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.meta_underlined = false
	label.add_theme_font_size_override("normal_font_size", TextSize.px(font_size))
	label.add_theme_color_override("default_color", color)
	label.text = bbcode
	return label


static func _pattern(id: String) -> RegEx:
	if not _patterns.has(id):
		var word: String = TranslationServer.translate("keyword.%s.name" % id)
		_patterns[id] = RegEx.create_from_string("(?i)\\b%s(?:s|es)?\\b" % word)
	return _patterns[id]
