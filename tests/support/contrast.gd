class_name Contrast
extends RefCounted
## WCAG 2.2 contrast ratio of two colours, for readability tests.

## Minimum contrast ratio for text against its background.
const READS: float = 4.5


## Returns the contrast ratio of `first` and `second`, from 1 to 21.
static func ratio(first: Color, second: Color) -> float:
	var a: float = first.srgb_to_linear().get_luminance()
	var b: float = second.srgb_to_linear().get_luminance()
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
