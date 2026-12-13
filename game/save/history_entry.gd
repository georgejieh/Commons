class_name HistoryEntry
extends RefCounted
## One finished full run in the profile's history: ID, generation, outcome, class, final
## Year, household, stake and the surname keys of the families that died. Names are stored
## as keys so they can still be shown after the run is gone.

## Class value for a run that ended as a landlord.
const LANDLORD: String = "landlord"
## Class value for a run that ended as a peasant.
const PEASANT: String = "peasant"

## ID of the finished run.
var run_id: String = ""
## Generation of the finished run.
var generation: int = 0
## ID of the ending or death the run finished with.
var outcome: String = ""
## LANDLORD or PEASANT.
var class_id: String = PEASANT
## The Year the run ended in, from 1.
var year: int = 1
## ID of the household the run was played with, or empty.
var household: String = ""
## The stake the run was played at, from 0.
var stake: int = 0
## Surname keys of the families that died in the run.
var dead: Array[String] = []


## Creates the entry from its saved dictionary.
static func from_dict(data: Dictionary) -> HistoryEntry:
	var entry: HistoryEntry = HistoryEntry.new()
	entry.run_id = str(data["run_id"])
	entry.generation = int(data["generation"])
	entry.outcome = str(data["outcome"])
	entry.class_id = str(data["class"])
	entry.year = int(data["year"])
	entry.household = str(data["household"])
	entry.stake = int(data["stake"])
	entry.dead.assign(data["dead"])
	return entry


## The entry as a dictionary for saving in the profile.
func to_dict() -> Dictionary:
	return {
		"run_id": run_id,
		"generation": generation,
		"outcome": outcome,
		"class": class_id,
		"year": year,
		"household": household,
		"stake": stake,
		"dead": dead.duplicate(),
	}


## True when `value` is a dictionary with every field present and of the right type.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	for key: String in ["run_id", "outcome", "household"]:
		if not data.get(key) is String:
			return false
	if not [LANDLORD, PEASANT].has(data.get("class")):
		return false
	for key: String in ["generation", "year", "stake"]:
		if not ProfileData.is_count(data.get(key)):
			return false
	if not data.get("dead") is Array:
		return false
	var names: Array = data["dead"]
	for name_key: Variant in names:
		if not name_key is String:
			return false
	return true
