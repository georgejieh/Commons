class_name SumLines
extends RefCounted
## How a written sum is laid in a lane (ADR 0046): on one line where it fits; else its
## factors hold one line and its total the next, starting with "="; and only where the
## factors alone do not fit do they break, after a "×", each line taking as many as fit, so
## the longer part comes first. A line of a text is a sum where it holds " = ", and its
## factors part at " × ". The breaks are written into the text and every other space in a
## laid sum's factors is a no-break space, so the label breaks them nowhere else and a slip
## narrowed round them stops at their longest line.

## Between a sum's factors, where its line may break.
const TIMES: String = " × "
## Between a sum's factors and its total.
const EQUALS: String = " = "
## A space a line is never broken at.
const NO_BREAK: String = "\u00a0"


## text with each sum in it laid in label's lane, its width, at label's type.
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


## The lines a sum is laid on, where fits says whether a line fits the lane.
static func lines_of(sum: String, fits: Callable) -> PackedStringArray:
	var whole: String = _held(sum)
	if fits.call(whole):
		return PackedStringArray([whole])
	var at: int = sum.rfind(EQUALS)
	var factors: PackedStringArray = sum.substr(0, at).split(TIMES)
	var made: PackedStringArray = []
	var line: String = ""
	for index: int in factors.size():
		var piece: String = factors[index] + ("" if index == factors.size() - 1 else " ×")
		var tried: String = _held(piece if line.is_empty() else line + " " + piece)
		if line.is_empty() or fits.call(tried):
			line = tried
		else:
			made.append(line)
			line = _held(piece)
	made.append(line)
	# The total's "=" holds to it; what follows it, a debuff's cut, may break off after it.
	made.append(EQUALS.strip_edges() + NO_BREAK + sum.substr(at + EQUALS.length()))
	return made


static func _held(line: String) -> String:
	return line.replace(" ", NO_BREAK)
