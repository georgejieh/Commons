class_name Roster
extends RefCounted
## The village's households during a run. Before each Set, families in reeducation count
## down, sent-down youth arrive while too few opponents are available, and opponents are
## seated. Draws use the events stream, except a youth's given name (names stream).

## Prefix of a sent-down youth's family ID, followed by a running number.
const YOUTH_PREFIX: String = "youth_"


## Builds a new run's roster: every starting family plus any unlocked.
static func start(state: RunState, book: VillageBook, unlocked: Array[String]) -> void:
	state.roster.clear()
	for family: FamilyDef in book.families:
		var joins: bool = family.unlock == FamilyDef.Unlock.START
		if joins or unlocked.has(family.id):
			state.roster.append(RosterEntry.new(family.id))


## Prepares the roster for a Set and seats its opponents. Returns the families that
## returned from reeducation, in roster order.
static func prepare_set(state: RunState, book: VillageBook, stream: RandomStream) -> Array[String]:
	var returned: Array[String] = []
	for found: RosterEntry in state.roster:
		if found.status == RosterEntry.Status.REEDUCATION:
			found.return_timer -= 1
			if found.return_timer <= 0:
				found.status = RosterEntry.Status.ACTIVE
				found.return_timer = 0
				returned.append(found.family_id)
	var open: Array[RosterEntry] = available(state)
	while open.size() < book.opponents:
		open.append(_spawn_youth(state, book, stream))
	var table: Array[String] = [RunState.DEFAULT_TABLE[0]]
	for seat: int in book.opponents:
		var pick: RosterEntry = open[stream.next_int(0, open.size() - 1)]
		open.erase(pick)
		pick.sets_seated += 1
		table.append(pick.family_id)
	state.table = table
	return returned


## Active roster entries, which can be seated.
static func available(state: RunState) -> Array[RosterEntry]:
	return state.roster.filter(
		func(found: RosterEntry) -> bool: return found.status == RosterEntry.Status.ACTIVE
	)


## The roster entry for `family_id`, or null.
static func entry(state: RunState, family_id: String) -> RosterEntry:
	for found: RosterEntry in state.roster:
		if found.family_id == family_id:
			return found
	return null


## Sends a family to reeducation for `book.reeducation_sets` Sets. The timer is one longer
## because the preparation that returns the family also counts down.
static func reeducate(state: RunState, family_id: String, book: VillageBook) -> void:
	var found: RosterEntry = entry(state, family_id)
	if found == null:
		return
	found.status = RosterEntry.Status.REEDUCATION
	found.return_timer = book.reeducation_sets + 1


## The family definition behind a roster entry, or its youth template.
static func definition(book: VillageBook, found: RosterEntry) -> FamilyDef:
	if not found.template_id.is_empty():
		return book.family(found.template_id)
	return book.family(found.family_id)


## Surname key for a roster entry.
static func name_key(book: VillageBook, found: RosterEntry) -> String:
	if not found.name_key.is_empty():
		return found.name_key
	return definition(book, found).name_key


## Bot configuration for a seated family. Rising families gain a tier every
## `rise_sets` Sets. Village families use their drifted personality; youth never drift.
static func config_for(
	book: VillageBook, found: RosterEntry, seed_value: int, drift: VillageDrift = null
) -> BotConfig:
	var family: FamilyDef = definition(book, found)
	var config: BotConfig = BotConfig.from_personality(
		personality_for(book, found, drift), seed_value
	)
	if family.rising:
		@warning_ignore("integer_division")
		var gained: int = maxi(found.sets_seated - 1, 0) / book.rise_sets
		var tier: int = mini(config.tier + gained, BotConfig.Tier.HARD)
		config.tier = tier as BotConfig.Tier
	return config


## The personality an entry plays by: its family's, adjusted by drift, or a youth
## template's own.
static func personality_for(
	book: VillageBook, found: RosterEntry, drift: VillageDrift = null
) -> Personality:
	var family: FamilyDef = definition(book, found)
	if drift != null and found.template_id.is_empty():
		return drift.personality(family)
	return family.personality


static func _spawn_youth(state: RunState, book: VillageBook, stream: RandomStream) -> RosterEntry:
	var templates: Array[FamilyDef] = book.youth_templates
	var template: FamilyDef = templates[stream.next_int(0, templates.size() - 1)]
	var spawned: int = 0
	for found: RosterEntry in state.roster:
		if not found.template_id.is_empty():
			spawned += 1
	var arrival: RosterEntry = RosterEntry.new(YOUTH_PREFIX + str(spawned))
	arrival.template_id = template.id
	arrival.name_key = _free_surname(state, book, stream)
	state.roster.append(arrival)
	RunNames.name_arrival(state, arrival)
	return arrival


## A youth surname no living family holds, or any when all are taken. Never the player's.
static func _free_surname(state: RunState, book: VillageBook, stream: RandomStream) -> String:
	var held: Array[String] = []
	for found: RosterEntry in state.roster:
		if found.status != RosterEntry.Status.DEAD:
			held.append(found.name_key)
	var others: Array[String] = []
	for key: String in book.youth_surnames:
		if not state.names.shares_player_surname(key):
			others.append(key)
	var free: Array[String] = []
	for key: String in others:
		if not held.has(key):
			free.append(key)
	if free.is_empty():
		free = others
	return free[stream.next_int(0, free.size() - 1)]
