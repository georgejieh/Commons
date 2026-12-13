class_name TextSize
extends RefCounted
## The single source of font sizes. The player picks Standard, Large or Largest; every font
## size in ui/ calls px(), which is the base size times that choice's factor, never under
## the minimum. Text in a fixed box shrinks from px() down to least(). Art that holds a
## letter (rank glyphs, seals, stamps) keeps its own size and does not use this.

## The settings defaults, which hold the text scales and the minimum sizes.
const PARAMS: SettingsParams = SettingsStore.DEFAULTS
## The setting that holds the chosen text size.
const SETTING: String = "text_size"


## The size to draw text at, given its Standard size `base`. Display type (a base of
## display_text_px or more) keeps its size.
static func px(base: int) -> int:
	if is_display(base):
		return base
	return maxi(roundi(base * factor()), PARAMS.least_text_px)


## True when `base` is display type, which does not scale.
static func is_display(base: int) -> bool:
	return base >= PARAMS.display_text_px


## The smallest size fitted text may shrink to: `floor_size`, but never below the global minimum.
static func least(floor_size: int) -> int:
	return maxi(floor_size, PARAMS.least_text_px)


## The factor the chosen size multiplies a font size by.
static func factor() -> float:
	return PARAMS.text_scales[level()]


## The chosen size index: 0 for Standard up to count() - 1 for Largest; 0 without settings.
static func level() -> int:
	return clampi(int(SettingsStore.value_or(SETTING, 0)), 0, count() - 1)


## The number of text sizes.
static func count() -> int:
	return PARAMS.text_scales.size()


## The largest size from px(`base`) down to least(`floor_size`) for which `fits` returns
## true, for text in a fixed box; least(`floor_size`) when none does.
static func fit(base: int, floor_size: int, fits: Callable) -> int:
	var font_size: int = px(base)
	while font_size > least(floor_size) and not bool(fits.call(font_size)):
		font_size -= 1
	return maxi(font_size, least(floor_size))
