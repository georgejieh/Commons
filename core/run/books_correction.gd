class_name BooksCorrection
extends RefCounted
## What one books command corrected, carried by its BOOKS_CORRECTED event: each figure that
## differed, its true and reported values, and the consequences. A correction with no
## figures is an offence with nothing to correct, such as a save whose seal failed.

## Figures that differed, in RunCorrections.FIGURES order.
var figures: Array[String] = []
## True value of each figure, at the same index as `figures`.
var true_values: Array[float] = []
## Value reported for each figure, at the same index as `figures`.
var reported: Array[float] = []
## Percent points this correction raised every later target by.
var norm_added: int = 0
## Percent points this correction raised both shops' prices by.
var price_added: int = 0
## Figures this correction hid.
var dark: Array[String] = []


## Records one figure that differed, with its true value and the value reported.
func add(figure: String, true_value: float, reported_value: float) -> void:
	figures.append(figure)
	true_values.append(true_value)
	reported.append(reported_value)


## Returns true when no figure differed.
func is_empty() -> bool:
	return figures.is_empty()


## Returns one line for logs: each figure as true>reported, then the consequences.
func describe() -> String:
	var parts: PackedStringArray = []
	for index: int in figures.size():
		parts.append("%s %s>%s" % [figures[index], true_values[index], reported[index]])
	if norm_added > 0:
		parts.append("norm+%d%%" % norm_added)
	if price_added > 0:
		parts.append("prices+%d%%" % price_added)
	for figure: String in dark:
		parts.append("%s dark" % figure)
	return ", ".join(parts)
