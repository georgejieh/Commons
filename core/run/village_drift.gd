class_name VillageDrift
extends RefCounted
## How far each family has drifted from its definition over the generations: an offset in
## steps for each of five personality levels and a shift of its base voice pitch. From the
## second generation each level may move one step (never past LOW or HIGH) and the pitch
## shifts within a limit. Draws are seeded by the generation alone, and the shared definitions
## are never changed: personality() returns a copy.

## Personality traits that can drift, named as Personality holds them.
const TRAITS: Array[String] = ["bomb_aggression", "cooperation", "honesty", "ambition", "grudge"]
## Name the generation's drift stream is seeded with.
const STREAM: String = "drift"
## Key of a family's trait offsets in the saved drift.
const LEVELS_KEY: String = "levels"
## Key of a family's pitch shift in the saved drift.
const PITCH_KEY: String = "pitch"

## Offsets in steps by family ID, then by trait; a missing trait has not moved.
var levels: Dictionary[String, Dictionary] = {}
## Pitch shift by family ID, as a fraction of the family's own pitch.
var pitch: Dictionary[String, float] = {}


## Returns `previous` moved by a draw for `generation`. Generation 1 is the village as
## defined, so it adds no drift.
static func next(previous: VillageDrift, generation: int, village: VillageBook) -> VillageDrift:
	var drift: VillageDrift = VillageDrift.from_dict(previous.to_dict())
	if generation < 2:
		return drift
	var stream: RandomStream = RandomStream.new(RandomStreams.derive_seed(generation, STREAM))
	for family: FamilyDef in village.families:
		drift._move(family, stream, village)
	return drift


## Returns a copy of the family's personality with its drift applied.
func personality(family: FamilyDef) -> Personality:
	var drifted: Personality = family.personality.duplicate() as Personality
	for trait_name: String in TRAITS:
		var level: int = int(drifted.get(trait_name)) + offset(family.id, trait_name)
		drifted.set(trait_name, clampi(level, Personality.Level.LOW, Personality.Level.HIGH))
	return drifted


## Returns the steps a family's trait has moved.
func offset(family_id: String, trait_name: String) -> int:
	var family_levels: Dictionary = levels.get(family_id, {})
	return int(family_levels.get(trait_name, 0))


## Returns the factor to multiply the family's own pitch by.
func pitch_factor(family_id: String) -> float:
	return 1.0 + pitch.get(family_id, 0.0)


## True when no family has drifted, as in the first generation.
func is_empty() -> bool:
	return levels.is_empty() and pitch.is_empty()


func _move(family: FamilyDef, stream: RandomStream, village: VillageBook) -> void:
	var old_levels: Dictionary = levels.get(family.id, {})
	var moved: Dictionary = old_levels.duplicate()
	for trait_name: String in TRAITS:
		# Always make both draws, so one family's luck never shifts another's.
		var roll: float = stream.next_float()
		var direction: int = stream.next_int(0, 1) * 2 - 1
		if roll >= village.drift_chance:
			continue
		var current: int = int(moved.get(trait_name, 0))
		var level: int = int(family.personality.get(trait_name)) + current + direction
		if level >= Personality.Level.LOW and level <= Personality.Level.HIGH:
			moved[trait_name] = current + direction
	if not moved.is_empty():
		levels[family.id] = moved
	var pitch_change: float = (stream.next_float() * 2.0 - 1.0) * village.pitch_step
	var shift: float = pitch.get(family.id, 0.0) + pitch_change
	pitch[family.id] = clampf(shift, -village.pitch_limit, village.pitch_limit)


## Rebuilds the drift from its save data.
static func from_dict(data: Dictionary) -> VillageDrift:
	var drift: VillageDrift = VillageDrift.new()
	for family_id: String in data:
		var row: Dictionary = data[family_id]
		var moved: Dictionary = {}
		for trait_name: String in row[LEVELS_KEY]:
			moved[trait_name] = int(row[LEVELS_KEY][trait_name])
		if not moved.is_empty():
			drift.levels[family_id] = moved
		drift.pitch[family_id] = RunState.float_from_text(str(row[PITCH_KEY]))
	return drift


## Returns the drift as save data, with each pitch as exact text.
func to_dict() -> Dictionary:
	var data: Dictionary = {}
	var families: Array[String] = []
	families.assign(levels.keys())
	for family_id: String in pitch:
		if not families.has(family_id):
			families.append(family_id)
	for family_id: String in families:
		var moved: Dictionary = levels.get(family_id, {})
		data[family_id] = {
			LEVELS_KEY: moved.duplicate(),
			PITCH_KEY: RunState.float_text(pitch.get(family_id, 0.0)),
		}
	return data


## True when `value` maps families to levels (known traits with whole offsets of at most two
## steps) and a pitch of 16 hex digits.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	for family_id: Variant in data:
		if not family_id is String or not data[family_id] is Dictionary:
			return false
		var row: Dictionary = data[family_id]
		if not row.get(LEVELS_KEY) is Dictionary or not row.get(PITCH_KEY) is String:
			return false
		var text: String = row[PITCH_KEY]
		if text.length() != 16 or not text.is_valid_hex_number():
			return false
		var moved: Dictionary = row[LEVELS_KEY]
		for trait_name: Variant in moved:
			var steps: Variant = moved[trait_name]
			if not TRAITS.has(trait_name) or not RunState.is_whole(steps):
				return false
			if absf(steps) > Personality.Level.HIGH:
				return false
	return true
