class_name ContentStamp
extends RefCounted
## Fingerprint of the game version and every definition a run draws from, stored in a
## save's extras. Commands name shelf slots, so they replay correctly only against the pools
## the save was made with. A save with a different or missing stamp resumes at its checkpoint
## (the start of its Quota) and drops the commands since.

## Key of the stamp in a save's extras.
const KEY: String = "content"
## The project setting that holds the game's version.
const VERSION_SETTING: String = "application/config/version"
## Value types included in a definition's fingerprint: those that are the same on every launch.
const PLAIN: Array[int] = [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME]

static var _current: String = ""


## Returns this build's stamp.
static func current() -> String:
	if _current.is_empty():
		var version: String = str(ProjectSettings.get_setting(VERSION_SETTING, ""))
		_current = of(drawn(), version)
	return _current


## Returns every resource a run draws from, in a fixed order: the pool definitions, the
## bosses, the village and its families, then the numbers that size the shelves and ladder.
static func drawn() -> Array[Resource]:
	var found: Array[Resource] = []
	found.append_array(RunPools.STORE_CADRES.cadres)
	found.append_array(RunPools.MARKET_CADRES.cadres)
	found.append_array(RunPools.DIRECTIVES.directives)
	found.append_array(RunPools.STORE_CAMPAIGNS.campaigns)
	found.append_array(RunPools.MARKET_CAMPAIGNS.campaigns)
	found.append_array(RunPools.REFORMS.reforms)
	found.append_array(RunPools.DEBUFFS.debuffs)
	found.append_array(RunPools.BOSSES.all())
	found.append(RunPools.BOSSES)
	found.append_array(_village(RunDefaults.VILLAGE))
	found.append_array([RunPools.STORE, RunPools.MARKET, RunPools.LADDER, RunPools.PLOT_CARDS])
	found.append_array([RunPools.DECK_CARDS, RunDefaults.PLOT_UPGRADES, RunDefaults.PARAMS])
	found.append_array(RunPools.STORE.envelopes + RunPools.MARKET.envelopes)
	return found


# The village book and each family and youth template, with their personalities and shifts.
static func _village(village: VillageBook) -> Array[Resource]:
	var found: Array[Resource] = [village]
	for family: FamilyDef in village.families + village.youth_templates:
		found.append(family)
		if family.personality != null:
			found.append(family.personality)
		found.append_array(family.shifts)
	return found


## Returns the stamp of `definitions` under `version`: the version, then a hash of each
## definition's plain values and its dictionaries and arrays of plain values.
static func of(definitions: Array[Resource], version: String) -> String:
	var lines: PackedStringArray = []
	for definition: Resource in definitions:
		lines.append(_line(definition))
	return "%s:%s" % [version, "\n".join(lines).sha256_text()]


## Returns this build's stamp as save extras, for a tool that writes a save itself.
static func extras() -> Dictionary:
	return {KEY: current()}


## True when `saved` extras carry this build's stamp.
static func matches(saved: Dictionary) -> bool:
	return str(saved.get(KEY, "")) == current()


## Returns `data` reduced to its checkpoint: no commands since and no recorded decisions, so
## the villagers decide again, live.
static func at_checkpoint(data: Dictionary) -> Dictionary:
	var kept: Dictionary = data.duplicate()
	kept["commands"] = []
	kept["decisions"] = []
	kept[RunRecord.WRITTEN_KEY] = true
	return kept


static func _line(definition: Resource) -> String:
	var parts: PackedStringArray = []
	for property: Dictionary in definition.get_property_list():
		if not int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var value: Variant = definition.get(str(property["name"]))
		if _is_plain(value):
			parts.append("%s=%s" % [property["name"], var_to_str(value)])
	return ";".join(parts)


# True for a plain value or a dictionary or array of them. A Resource is excluded because
# its text includes its memory address.
static func _is_plain(value: Variant) -> bool:
	if value is Dictionary:
		var entries: Dictionary = value
		for key: Variant in entries:
			if not PLAIN.has(typeof(key)) or not PLAIN.has(typeof(entries[key])):
				return false
		return true
	if value is Array:
		var items: Array = value
		for item: Variant in items:
			if not PLAIN.has(typeof(item)):
				return false
		return true
	if typeof(value) >= TYPE_PACKED_BYTE_ARRAY:
		return true
	return PLAIN.has(typeof(value))
