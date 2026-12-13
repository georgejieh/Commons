class_name ToolStats
extends RefCounted
## Percentile helpers for the tools. `nearest_rank` returns a measured value, for budgets such
## as p99; `interpolated` blends the two nearest values, for smooth curves from small samples.


## Returns the nearest-rank percentile of `sorted`: the element at size * percent / 100, or
## the last one. Returns 0 when `sorted` is empty.
static func nearest_rank(sorted: PackedFloat64Array, percent: int) -> float:
	if sorted.is_empty():
		return 0.0
	@warning_ignore("integer_division")
	return sorted[mini(sorted.size() - 1, sorted.size() * percent / 100)]


## Returns the value at `fraction` (0 to 1) of `sorted`, interpolated between the two nearest
## elements. Returns 0 when `sorted` is empty.
static func interpolated(sorted: PackedFloat64Array, fraction: float) -> float:
	if sorted.is_empty():
		return 0.0
	var position: float = fraction * (sorted.size() - 1)
	var below: int = floori(position)
	var above: int = mini(below + 1, sorted.size() - 1)
	return lerpf(sorted[below], sorted[above], position - below)


## Returns a sorted copy of `values`.
static func sorted_of(values: PackedFloat64Array) -> PackedFloat64Array:
	var copy: PackedFloat64Array = values.duplicate()
	copy.sort()
	return copy
