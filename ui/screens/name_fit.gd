class_name NameFit
extends RefCounted
## Sets a name so lines break only between words or after a hyphen; when a word is wider
## than the available width the font shrinks, down to a minimum. Callers pass sizes from
## TextSize: the maximum as `TextSize.px` and the minimum as `TextSize.least`.

## Minimum font size for a name on full-size paper; compact papers use their own minimum.
const LEAST: int = 16


## Largest font size from `base` down to `min_size` at which every word of `text` fits in
## `max_width`.
static func size_for(font: Font, text: String, max_width: float, base: int, min_size: int) -> int:
	var font_size: int = base
	while font_size > min_size and not words_fit(font, text, max_width, font_size):
		font_size -= 1
	return font_size


## Largest font size from `base` down to `min_size`, in steps of `step`, at which `text`
## fits on one line of `max_width`; the last size tried if none does, which may be below
## `min_size` by up to a step.
static func one_line_size(
	font: Font, text: String, max_width: float, base: int, min_size: int, step: int = 1
) -> int:
	var font_size: int = base
	while (
		font_size > min_size
		and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width
	):
		font_size -= step
	return font_size


## True when every word of `text` at `font_size` is no wider than `max_width`. Lines may
## break after a hyphen, so each part of a hyphenated word is measured separately.
static func words_fit(font: Font, text: String, max_width: float, font_size: int) -> bool:
	for word: String in text.replace("-", "- ").split(" ", false):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			return false
	return true


## Sets `label` to `text` at the largest size that fits `max_width`, wrapping only between
## words.
static func apply(label: Label, text: String, max_width: float, base: int, min_size: int) -> void:
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	var font: Font = label.get_theme_font("font")
	label.add_theme_font_size_override("font_size", size_for(font, text, max_width, base, min_size))


## True when no word of the label's text is wider than the label, for tests.
static func label_fits(label: Label) -> bool:
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var wrapping: bool = label.autowrap_mode == TextServer.AUTOWRAP_WORD
	return wrapping and words_fit(font, label.text, label.size.x + 0.5, font_size)
