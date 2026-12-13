class_name RunIdentity
extends RefCounted
## Identifies a run: its ID, kind, household, stake, finished-run count and generation.
## The profile uses the ID to record a run once; Continue uses the kind to rebuild it.
## A tutorial run is never saved.

## The kind of run: demo, full or tutorial.
enum Kind { DEMO, FULL, TUTORIAL }

## The run's ID, made by make_id.
var id: String = ""
## The run's kind.
var kind: Kind = Kind.DEMO
## The household picked at run setup, or empty for none.
var household: String = ""
## The stake the run began with.
var stake: int = 0
## Finished runs the profile held when this run started; used for unlocks.
var finished_runs: int = 0
## Generation of the family playing this run, from 1; 0 for a run outside the profile.
var generation: int = 0
## Entries the family's file held when this run started; each raises every target. 0 for
## a run outside the profile and for any run that is not a full one.
var file_entries: int = 0


## Makes a run ID from its seed and start time.
static func make_id(seed_value: int, start_time: int) -> String:
	return "%d-%d" % [seed_value, start_time]


## Rebuilds an identity from the run save; `file_entries` may be missing.
static func from_dict(data: Dictionary) -> RunIdentity:
	var identity: RunIdentity = RunIdentity.new()
	identity.id = str(data["id"])
	identity.kind = int(data["kind"]) as Kind
	identity.household = str(data["household"])
	identity.stake = int(data["stake"])
	identity.finished_runs = int(data["finished_runs"])
	identity.generation = int(data["generation"])
	identity.file_entries = int(data.get("file_entries", 0))
	return identity


## The identity as a map for the run save.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"kind": kind,
		"household": household,
		"stake": stake,
		"finished_runs": finished_runs,
		"generation": generation,
		"file_entries": file_entries,
	}


## True for a full run, not the demo or the tutorial.
func is_full() -> bool:
	return kind == Kind.FULL


## True for the tutorial, which is never saved.
func is_tutorial() -> bool:
	return kind == Kind.TUTORIAL


## True when `value` holds every field with a valid type. `file_entries` is checked only
## when present, so older identities validate.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	if not data.get("id") is String or not data.get("household") is String:
		return false
	var keys: Array[String] = ["kind", "stake", "finished_runs", "generation"]
	if data.has("file_entries"):
		keys.append("file_entries")
	for key: String in keys:
		var number: Variant = data.get(key)
		if not RunState.is_count(number):
			return false
	return int(data["kind"]) < Kind.size()
