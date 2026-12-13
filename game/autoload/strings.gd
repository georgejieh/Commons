class_name StringTable
extends Node
## The Strings autoload: builds text that needs more than tr(), such as count lines and
## score figures.


## Returns the count line for `key` with `amount`, using the ".one" form for exactly one
## when the table has it.
func count(key: String, amount: int) -> String:
	var chosen: String = key + ".one" if amount == 1 and _has(key + ".one") else key
	return tr(chosen).format({"count": amount})


## Formats a score in short-scale form, with suffixes from the table.
func score(value: float) -> String:
	return ScoreFormat.short(value, _suffixes())


## Formats a Rate or Zeal, with one decimal when it is not whole.
func factor(value: float) -> String:
	return ScoreFormat.factor(value, _suffixes())


func _has(key: String) -> bool:
	return tr(key) != key


func _suffixes() -> PackedStringArray:
	var suffixes: PackedStringArray = []
	for key: String in ScoreFormat.SUFFIX_KEYS:
		suffixes.append(tr(key))
	return suffixes
