class_name ToolOptions
extends RefCounted
## Parses the command line of a tool run with --script. Each --name takes the next word as its
## value unless that word is another --flag, so a flag can stand alone. Typed reads validate
## and keep the first fault; `failed()` prints it with the usage line and the tool exits 2.
## Relative paths resolve under the project folder; absolute paths are used as given.

## Default bound for integer reads; larger than any count or seed a tool takes.
const LIMIT: int = 1 << 62

var _values: Dictionary[String, String] = {}
var _usage: String
var _problem: String = ""


## Parses `args`, by default the tool's own arguments after "--".
func _init(usage: String, args: PackedStringArray = OS.get_cmdline_user_args()) -> void:
	_usage = usage
	var index: int = 0
	while index < args.size():
		var name: String = args[index].trim_prefix("--")
		var has_value: bool = index + 1 < args.size() and not args[index + 1].begins_with("--")
		_values[name] = args[index + 1] if has_value else ""
		index += 2 if has_value else 1


## Returns `given` as an absolute path: relative paths go under res://.
static func resolve(given: String) -> String:
	return given if given.is_absolute_path() else "res://" + given


## Returns true when `--name` was given, with or without a value.
func has(name: String) -> bool:
	return _values.has(name)


## Returns the value of `--name`, or `fallback` if it was not given.
func text(name: String, fallback: String = "") -> String:
	return _values.get(name, fallback)


## Returns the integer value of `--name`, or `fallback` if it was not given. A non-integer or
## a value outside `lowest` to `highest` is recorded as a fault and `fallback` is returned.
func integer(name: String, fallback: int, lowest: int = -LIMIT, highest: int = LIMIT) -> int:
	if not has(name):
		return fallback
	var value: String = text(name)
	if not value.is_valid_int():
		refuse("--%s takes a whole number, not '%s'." % [name, value])
		return fallback
	var parsed: int = value.to_int()
	if parsed < lowest or parsed > highest:
		refuse(
			_bounds(
				name,
				"" if lowest == -LIMIT else str(lowest),
				"" if highest == LIMIT else str(highest)
			)
		)
		return fallback
	return parsed


## Returns the float value of `--name`, or `fallback` if it was not given. A non-number or a
## value outside `lowest` to `highest` is recorded as a fault and `fallback` is returned.
func number(name: String, fallback: float, lowest: float = -INF, highest: float = INF) -> float:
	if not has(name):
		return fallback
	var value: String = text(name)
	if not value.is_valid_float():
		refuse("--%s takes a number, not '%s'." % [name, value])
		return fallback
	var parsed: float = value.to_float()
	if parsed < lowest or parsed > highest:
		refuse(
			_bounds(
				name, "" if is_inf(lowest) else str(lowest), "" if is_inf(highest) else str(highest)
			)
		)
		return fallback
	return parsed


## Returns the path given for `--name`, or `fallback`, resolved by `resolve()`.
func path(name: String, fallback: String) -> String:
	return resolve(text(name, fallback))


## Records a fault found by the tool; only the first one is reported.
func refuse(problem: String) -> void:
	if _problem.is_empty():
		_problem = problem


## Returns true when any read found a fault, after printing it and the usage line.
func failed() -> bool:
	if _problem.is_empty():
		return false
	printerr(_problem)
	printerr("Usage: %s" % _usage)
	return true


## Returns the out-of-bounds message; an empty bound means no limit on that side.
func _bounds(name: String, lowest: String, highest: String) -> String:
	if lowest.is_empty():
		return "--%s takes at most %s." % [name, highest]
	if highest.is_empty():
		return "--%s takes at least %s." % [name, lowest]
	return "--%s takes from %s to %s." % [name, lowest, highest]
