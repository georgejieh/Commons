class_name RunPlace
extends RefCounted
## Formats the player's position in the run, such as "Year 1 · Small Quota · Round 1 of 4",
## and lists every such line so the calendar leaf can be sized for the longest.

## Number of Years the longest-line search covers (every one-digit Year).
const YEARS_WRITTEN: int = 9


## Returns the position line for a Year, Set type and round number out of `rounds`.
static func line(year: int, set_type: int, round_number: int, rounds: int) -> String:
	var set_name: String = TranslationServer.translate("set.type.%d" % set_type)
	var place: Dictionary = {"year": year, "set": set_name, "round": round_number, "rounds": rounds}
	return TranslationServer.translate("table.status").format(place)


## Returns every position line for runs whose Sets have up to `rounds` rounds.
static func lines(rounds: int) -> Array[String]:
	var result: Array[String] = []
	for set_type: int in RunState.SetType.size():
		for year: int in range(1, YEARS_WRITTEN + 1):
			for round_number: int in range(1, rounds + 1):
				result.append(line(year, set_type, round_number, rounds))
	return result
