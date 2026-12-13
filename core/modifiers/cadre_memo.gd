class_name CadreMemo
extends RefCounted
## One Cadre's own run state: integers by name, such as a picked rank or a count of Bombs
## seen. RunState keeps one per held Cadre. It is saved with the run, so it holds ints only.

## Key: Years a Cadre has been held, incremented at each Year's end.
const YEARS: String = "years"
## Key: the rank a Cadre picked when bought, for Cadres that need one.
const RANK: String = "rank"

## True when the effect fired visibly; the run loop logs CADRE_FIRED and clears it. Not saved.
var fired: bool = false
## Amount the effect fired for since the run loop last cleared it. Not saved.
var fired_amount: int = 0

var _values: Dictionary[String, int] = {}


## Returns a memo built from a saved name-to-number map; numbers are converted to ints.
static func from_dict(data: Dictionary) -> CadreMemo:
	var memo: CadreMemo = CadreMemo.new()
	for key: Variant in data:
		memo._values[str(key)] = int(data[key])
	return memo


## Returns true when `read` is a map of names to numbers.
static func is_valid(read: Variant) -> bool:
	if not read is Dictionary:
		return false
	var data: Dictionary = read
	for key: Variant in data:
		if not key is String or not (data[key] is int or data[key] is float):
			return false
	return true


## Returns a copy of the values as a name-to-int map, for saving.
func to_dict() -> Dictionary:
	return _values.duplicate()


## Returns a new memo with the same values, for previews that must not change the real one.
func copy() -> CadreMemo:
	return CadreMemo.from_dict(to_dict())


## Returns true when `key` has been set.
func has(key: String) -> bool:
	return _values.has(key)


## Returns the value under `key`, or `fallback` when unset.
func value(key: String, fallback: int = 0) -> int:
	return _values.get(key, fallback)


## Sets `key` to `amount`, replacing any value.
func put(key: String, amount: int) -> void:
	_values[key] = amount


## Adds `amount` to `key` and returns the new value.
func add(key: String, amount: int) -> int:
	_values[key] = value(key) + amount
	return _values[key]


## Records that the effect fired for `amount`, for the run loop to show.
func fire(amount: int = 1) -> void:
	fired = true
	fired_amount += amount


## Clears the fired flag and returns the accumulated amount.
func take_fired() -> int:
	var amount: int = fired_amount
	fired = false
	fired_amount = 0
	return amount
