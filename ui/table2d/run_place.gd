class_name RunPlace
extends RefCounted
## Where the player is in the run as the calendar's leaf writes it, "Year 1 · Small Quota ·
## Round 1 of 4", and every such line a run can show, so the leaf is cut for the longest.

## The Years the leaf is cut for: every one-digit Year.
const YEARS_WRITTEN: int = 9


## The place at a Year, a Set's type and a round of rounds.
static func line(year: int, set_type: int, at_round: int, rounds: int) -> String:
	var set_name: String = TranslationServer.translate("set.type.%d" % set_type)
	var place: Dictionary = {"year": year, "set": set_name, "round": at_round, "rounds": rounds}
	return TranslationServer.translate("table.status").format(place)


## Every place a run whose Sets play up to rounds rounds can show.
static func lines(rounds: int) -> Array[String]:
	var made: Array[String] = []
	for set_type: int in RunState.SetType.size():
		for year: int in range(1, YEARS_WRITTEN + 1):
			for at_round: int in range(1, rounds + 1):
				made.append(line(year, set_type, at_round, rounds))
	return made
