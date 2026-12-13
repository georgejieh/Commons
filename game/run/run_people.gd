class_name RunPeople
extends RefCounted
## Names and voices of the people in a run, read from the run state alone: a seated
## villager's full name, the player's, and a seated family's voice with the village's drift
## applied to a copy.


## Returns the full name of the family in `seat`, such as "Jianguo Wang", its surname alone
## for a run that names nobody, or the demo villager's surname when there is no roster.
static func seat_full_name(state: RunState, seat: int) -> String:
	var entry: RosterEntry = _seated(state, seat)
	if entry == null:
		var keys: Array[String] = RunStarter.DEMO_RUN.name_keys
		if seat < 0 or seat >= keys.size():
			return ""
		return TranslationServer.translate(keys[seat])
	var surname: String = TranslationServer.translate(Roster.name_key(RunDefaults.VILLAGE, entry))
	return Surnames.full_name(state.names.given_name(entry.family_id), surname)


## Returns the player's surname: the profile's when the run started, or the fallback.
static func player_surname(state: RunState) -> String:
	return Surnames.or_fallback(state.names.player_surname)


## Returns the player's full name, or their surname alone in a run that names nobody.
static func player_full_name(state: RunState) -> String:
	return Surnames.full_name(state.names.player_given_name(), player_surname(state))


## Returns a copy of the voice of the family in `seat` at the pitch the village's drift gave
## it, or null when the run has no roster. Youth templates never drift.
static func seat_voice(state: RunState, seat: int) -> VoiceProfile:
	var entry: RosterEntry = _seated(state, seat)
	if entry == null:
		return null
	var family: FamilyDef = Roster.definition(RunDefaults.VILLAGE, entry)
	if family == null or family.voice == null:
		return null
	var voice: VoiceProfile = family.voice.duplicate() as VoiceProfile
	if entry.template_id.is_empty():
		voice.playback_pitch = state.drift.pitch_factor(family.id)
	return voice


## Returns every surname a villager's seat can show: each family's and each youth's.
static func every_surname() -> Array[String]:
	var names: Array[String] = []
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		names.append(TranslationServer.translate(family.name_key))
	for key: String in RunDefaults.VILLAGE.youth_surnames:
		names.append(TranslationServer.translate(key))
	return names


static func _seated(state: RunState, seat: int) -> RosterEntry:
	if state.roster.is_empty() or seat <= 0 or seat >= state.table.size():
		return null
	return Roster.entry(state, state.table[seat])
