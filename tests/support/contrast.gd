class_name Contrast
extends RefCounted
## The contrast ratio of two colours as WCAG 2.2 has it, for tests of what must be read.

## What words must reach against their ground.
const READS: float = 4.5


## The contrast ratio of first and second, from 1 to 21.
static func ratio(first: Color, second: Color) -> float:
	var a: float = first.srgb_to_linear().get_luminance()
	var b: float = second.srgb_to_linear().get_luminance()
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
