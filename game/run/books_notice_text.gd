class_name BooksNoticeText
extends RefCounted
## Text of the notice shown when the books were corrected, built from a BooksCorrection.
## The true value of a dark figure is never printed; its line gives only the reported value.
## A broken seal with nothing corrected has its own short text.

## String key format for a figure's name, filled with the figure's name.
const NAME: String = "notice.name.%s"

## Line above the notice's heading.
var eyebrow: String = ""
## The notice's heading.
var title: String = ""
## Text under the heading.
var body: String = ""
## One line for each corrected figure, then a line for any rise in the Norm or the prices.
var lines: PackedStringArray = []
## The line saying a note went into the household's file.
var filed: String = ""


## Builds the notice for `correction`. `dark` lists the figures the run currently shows as
## dark; those figures also never have their true value printed.
static func of(correction: BooksCorrection, dark: Array[String]) -> BooksNoticeText:
	var text: BooksNoticeText = BooksNoticeText.new()
	text.eyebrow = TranslationServer.translate("notice.eyebrow")
	text.filed = TranslationServer.translate("notice.filed")
	if correction == null or correction.is_empty():
		text.title = TranslationServer.translate("notice.seal.title")
		text.body = TranslationServer.translate("notice.seal.body")
		return text
	text.title = TranslationServer.translate("notice.title")
	text.body = TranslationServer.translate("notice.body")
	for index: int in correction.figures.size():
		var figure: String = correction.figures[index]
		var reported: float = correction.reported[index]
		if dark.has(figure) or correction.dark.has(figure):
			var key: String = "notice.dark.norm" if figure == RunCorrections.NORM else "notice.dark"
			var values: Dictionary = {"name": _name(figure), "reported": _value(figure, reported)}
			text.lines.append(TranslationServer.translate(key).format(values))
			continue
		var figure_values: Dictionary = {
			"name": _name(figure),
			"recorded": _value(figure, correction.true_values[index]),
			"entered": _value(figure, reported),
		}
		text.lines.append(TranslationServer.translate("notice.figure").format(figure_values))
	if correction.norm_added > 0:
		text.lines.append(
			TranslationServer.translate("notice.norm").format({"percent": correction.norm_added})
		)
	if correction.price_added > 0:
		text.lines.append(
			TranslationServer.translate("notice.prices").format({"percent": correction.price_added})
		)
	return text


## Returns every line of the notice in reading order. For logs and tests.
func all_lines() -> PackedStringArray:
	var every: PackedStringArray = [eyebrow, title, body]
	every.append_array(lines)
	every.append(filed)
	return every


static func _name(figure: String) -> String:
	return TranslationServer.translate(NAME % figure)


# Progress is formatted as a score; every other figure as a whole number.
static func _value(figure: String, value: float) -> String:
	if figure == RunCorrections.PROGRESS:
		return Strings.score(value)
	return str(roundi(value))
