class_name SumLines
extends RefCounted
## Lays out written sums, such as "a × b = c", to fit a lane. A sum stays on one line if it
## fits; otherwise the factors take one line and the total, starting with "=", the next. If
## the factors alone do not fit they break after a "×", each line taking as many as fit. The
## breaks are written into the text and all other spaces become no-break spaces, so the label
## never breaks elsewhere. A line is a sum if it contains " = "; factors split at " × ".

## Separator between a sum's factors; the line may break after it.
const TIMES: String = " × "
## Separator between a sum's factors and its total.
const EQUALS: String = " = "
## A space at which a line is never broken.
const NO_BREAK: String = "\u00a0"


## Returns `text` with each sum laid out to fit the width of `label` at its font size.
static func lay(text: String, label: Label) -> String:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var lane: float = floorf(label.custom_minimum_size.x)
	var fits: Callable = func(line: String) -> bool:
		return ceilf(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) <= lane
	var lines: PackedStringArray = []
	for line: String in text.split("\n"):
		lines.append("\n".join(lines_of(line, fits)) if line.contains(EQUALS) else line)
	return "\n".join(lines)


## Returns the lines a sum is laid on; `fits` says whether a line fits the lane.
static func lines_of(sum: String, fits: Callable) -> PackedStringArray:
	var whole: String = _held(sum)
	if fits.call(whole):
		return PackedStringArray([whole])
	var equals_at: int = sum.rfind(EQUALS)
	var factors: PackedStringArray = sum.substr(0, equals_at).split(TIMES)
	var laid: PackedStringArray = []
	var line: String = ""
	for index: int in factors.size():
		var piece: String = factors[index] + ("" if index == factors.size() - 1 else " ×")
		var tried: String = _held(piece if line.is_empty() else line + " " + piece)
		if line.is_empty() or fits.call(tried):
			line = tried
		else:
			laid.append(line)
			line = _held(piece)
	laid.append(line)
	# The "=" is held to the total; anything after the total, such as a debuff's cut, may
	# break off after it.
	laid.append(EQUALS.strip_edges() + NO_BREAK + sum.substr(equals_at + EQUALS.length()))
	return laid


static func _held(line: String) -> String:
	return line.replace(" ", NO_BREAK)
