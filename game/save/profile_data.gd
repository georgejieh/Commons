class_name ProfileData
extends RefCounted
## The typed contents of the profile save. Profile reads and writes it; ProfileCommits
## decides what a run may change in it. A new profile has every field empty.

## Maximum finished runs kept in history; the oldest are dropped.
const HISTORY_CAP: int = 50
## Upper bound of the hidden corruption, which is clamped between 0 and this.
const CORRUPTION_MAX: float = 100.0
## Key of the landlord ending count. Older profiles lack it and derive it from history.
const LANDLORD_ENDINGS_KEY: String = "landlord_endings"
## Keys every schema 4 profile holds.
const KEYS: Array[String] = [
	"memory",
	"generation",
	"finished_runs",
	"wins",
	"history",
	"lineage",
	"stake",
	"corruption",
	"seen",
	"surname",
	"committed",
	"drift",
	"file",
]

## The village's memory of the player.
var memory: VillageMemory = VillageMemory.new()
## Runs the family has started; a new run is the next generation.
var generation: int = 0
## Full runs that reached an ending or a death.
var finished_runs: int = 0
## Full runs that survived the last Year.
var wins: int = 0
## Full runs that ended in a landlord's ending, not a death. Stored as a count so it
## survives the history cap.
var landlord_endings: int = 0
## One entry per finished full run, newest last, at most HISTORY_CAP.
var history: Array[HistoryEntry] = []
## Kind of lineage the last finished run left for the next one; empty for none.
var lineage_kind: String = ""
## Values of that lineage, as its kind defines them.
var lineage_values: Dictionary = {}
## The highest unlocked stake.
var stake: int = 0
## Hidden corruption, clamped between 0 and CORRUPTION_MAX.
var corruption: float = 0.0:
	set(value):
		corruption = clampf(value, 0.0, CORRUPTION_MAX)
## One-time tooltips already shown, and the tutorial once it is done or skipped.
var seen: Array[String] = []
## The family's surname, or empty before the player has set one.
var surname: String = ""
## ID of the run whose Quotas the profile last took. With committed_quota it prevents
## taking a Quota twice.
var committed_run: String = ""
## The last Quota taken from committed_run, or -1 for none.
var committed_quota: int = -1
## How far each family has drifted over the generations; updated when a full run starts.
var drift: VillageDrift = VillageDrift.new()
## The family's file: every offence the game acted on, oldest first. Only deleting the
## profile clears it.
var file: Array[FileEntry] = []


## Creates the profile from its saved dictionary.
static func from_dict(data: Dictionary) -> ProfileData:
	var profile: ProfileData = ProfileData.new()
	profile.memory = VillageMemory.from_dict(data["memory"])
	profile.generation = int(data["generation"])
	profile.finished_runs = int(data["finished_runs"])
	profile.wins = int(data["wins"])
	for entry: Dictionary in data["history"]:
		profile.history.append(HistoryEntry.from_dict(entry))
	profile.landlord_endings = int(
		data.get(LANDLORD_ENDINGS_KEY, profile.history_landlord_endings())
	)
	var lineage: Dictionary = data["lineage"]
	var values: Dictionary = lineage["values"]
	profile.lineage_kind = str(lineage["kind"])
	profile.lineage_values = values.duplicate(true)
	profile.stake = int(data["stake"])
	profile.corruption = RunState.float_from_text(str(data["corruption"]))
	profile.seen.assign(data["seen"])
	profile.surname = str(data["surname"])
	var committed: Dictionary = data["committed"]
	profile.committed_run = str(committed["run_id"])
	profile.committed_quota = int(committed["quota"])
	profile.drift = VillageDrift.from_dict(data["drift"])
	for entry: Dictionary in data["file"]:
		profile.file.append(FileEntry.from_dict(entry))
	return profile


## The profile as a dictionary for saving.
func to_dict() -> Dictionary:
	var entries: Array[Dictionary] = []
	for entry: HistoryEntry in history:
		entries.append(entry.to_dict())
	var filed: Array[Dictionary] = []
	for entry: FileEntry in file:
		filed.append(entry.to_dict())
	return {
		"memory": memory.to_dict(),
		"generation": generation,
		"finished_runs": finished_runs,
		"wins": wins,
		"landlord_endings": landlord_endings,
		"history": entries,
		"lineage": {"kind": lineage_kind, "values": lineage_values.duplicate(true)},
		"stake": stake,
		"corruption": RunState.float_text(corruption),
		"seen": seen.duplicate(),
		"surname": surname,
		"committed": {"run_id": committed_run, "quota": committed_quota},
		"drift": drift.to_dict(),
		"file": filed,
	}


## True when history has a record of the run.
func has_run(run_id: String) -> bool:
	return history.any(func(entry: HistoryEntry) -> bool: return entry.run_id == run_id)


## True when the family's file has an entry with this key.
func has_entry(key: String) -> bool:
	return file.any(func(entry: FileEntry) -> bool: return entry.key == key)


## Adds a finished run's record, dropping the oldest beyond HISTORY_CAP.
func add_history(entry: HistoryEntry) -> void:
	history.append(entry)
	while history.size() > HISTORY_CAP:
		history.pop_front()


## Number of landlord endings in history, used to start the count for older profiles.
func history_landlord_endings() -> int:
	var count: int = 0
	for entry: HistoryEntry in history:
		if entry.class_id == HistoryEntry.LANDLORD and not Endings.is_death(entry.outcome):
			count += 1
	return count


## True when `value` is a non-negative whole number (JSON reads integers as floats).
static func is_count(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == floorf(value)


## True when `data` is a complete schema 4 profile with every field of the right type.
static func is_valid(data: Dictionary) -> bool:
	for key: String in KEYS:
		if not data.has(key):
			return false
	if not _memory_valid(data["memory"]):
		return false
	for key: String in ["generation", "finished_runs", "wins", "stake"]:
		if not is_count(data[key]):
			return false
	if data.has(LANDLORD_ENDINGS_KEY) and not is_count(data[LANDLORD_ENDINGS_KEY]):
		return false
	if not _history_valid(data["history"]):
		return false
	if not _lineage_valid(data["lineage"]) or not _committed_valid(data["committed"]):
		return false
	if not _float_text_valid(data["corruption"]) or not data["surname"] is String:
		return false
	if not VillageDrift.is_valid(data["drift"]) or not _file_valid(data["file"]):
		return false
	return _strings_valid(data["seen"])


static func _file_valid(value: Variant) -> bool:
	if not value is Array:
		return false
	var entries: Array = value
	for entry: Variant in entries:
		if not FileEntry.is_valid(entry):
			return false
	return true


static func _history_valid(value: Variant) -> bool:
	if not value is Array:
		return false
	var entries: Array = value
	if entries.size() > HISTORY_CAP:
		return false
	for entry: Variant in entries:
		if not HistoryEntry.is_valid(entry):
			return false
	return true


## True when `value` is an array of strings.
static func _strings_valid(value: Variant) -> bool:
	if not value is Array:
		return false
	var items: Array = value
	for item: Variant in items:
		if not item is String:
			return false
	return true


## True when `value` maps families to one saved float per SetSummary kind.
static func _memory_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var remembered: Dictionary = value
	for row: Variant in remembered.values():
		if not row is Array:
			return false
		var counts: Array = row
		if counts.size() != SetSummary.Kind.size():
			return false
		for count: Variant in counts:
			if not _float_text_valid(count):
				return false
	return true


static func _lineage_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var lineage: Dictionary = value
	return lineage.get("kind") is String and lineage.get("values") is Dictionary


static func _committed_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var committed: Dictionary = value
	var quota: Variant = committed.get("quota")
	# The quota starts at -1 (none taken yet), so it is checked after adding 1.
	var is_number: bool = quota is int or quota is float
	return committed.get("run_id") is String and is_number and is_count(quota + 1)


## True when `value` is a float saved as 16 hex digits of bits (RunState.float_text).
static func _float_text_valid(value: Variant) -> bool:
	if not value is String:
		return false
	var text: String = value
	return text.length() == 16 and text.is_valid_hex_number()
