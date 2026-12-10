class_name Roster
extends RefCounted
## The village's households during a run. Before every Set, families in
## reeducation count down and may return, sent-down youth arrive while fewer than two
## opponents are available, and two available families are seated. All draws are on
## the events stream, but an arriving youth's given name, which is on the names stream.

## The start of a sent-down youth's family ID, followed by a running number.
const YOUTH_PREFIX: String = "youth_"


## A new run's roster: every family that starts in the village, plus any unlocked.
static func start(state: RunState, book: VillageBook, unlocked: Array[String]) -> void:
	state.roster.clear()
	for family: FamilyDef in book.families:
		var joins: bool = family.unlock == FamilyDef.Unlock.START
		if joins or unlocked.has(family.id):
			state.roster.append(RosterEntry.new(family.id))


## Readies the roster for a Set and seats its opponents. Returns the families back from
## reeducation for it, in roster order.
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


## The roster entries that are active, so can be seated.
static func available(state: RunState) -> Array[RosterEntry]:
	return state.roster.filter(
		func(found: RosterEntry) -> bool: return found.status == RosterEntry.Status.ACTIVE
	)


## The roster entry for the family ID, or null when the roster has none.
static func entry(state: RunState, family_id: String) -> RosterEntry:
	for found: RosterEntry in state.roster:
		if found.family_id == family_id:
			return found
	return null


## Sends a family away: it misses book.reeducation_sets Sets and is back for the one after.
## The timer is one longer, because the preparation that brings a family back counts too.
static func reeducate(state: RunState, family_id: String, book: VillageBook) -> void:
	var found: RosterEntry = entry(state, family_id)
	if found == null:
		return
	found.status = RosterEntry.Status.REEDUCATION
	found.return_timer = book.reeducation_sets + 1


## The definition behind a roster entry: its family, or the youth template it came from.
static func definition(book: VillageBook, found: RosterEntry) -> FamilyDef:
	if not found.template_id.is_empty():
		return book.family(found.template_id)
	return book.family(found.family_id)


## The surname shown for a roster entry.
static func name_key(book: VillageBook, found: RosterEntry) -> String:
	if not found.name_key.is_empty():
		return found.name_key
	return definition(book, found).name_key


## How a seated family plays this Set. Rising families gain a tier per rise_sets Sets. A
## village family plays by its personality as drift has moved it; youth never drift.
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


## The personality a roster entry plays by: its family's as drift has moved it, or a youth
## template's own, since youth never drift.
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


## A youth surname nobody living in the village holds, or any when all are taken; never
## the player's own (ADR 0028).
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
