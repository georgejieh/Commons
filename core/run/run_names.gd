class_name RunNames
extends RefCounted
## Given names for the player, every roster family and each youth who arrives later.
## Names are drawn from the generation's era pool on the naming stream, so no name repeats,
## none is blocked, and none forms a blocked pair with its holder's surname.

## The given-name pools by era, and the blocked names and pairs.
const BOOK: NameBook = preload("res://data/villagers/names.tres")
## Key of the player's entry in `given`.
const PLAYER: String = "player"

## False for a run that names nobody new (the demo and the tutorial).
var active: bool = false
## Generation whose pool names this run, from 1; 0 is treated as the first.
var generation: int = 0
## The player's surname text.
var player_surname: String = ""
## Given names by family ID, with the player's under PLAYER.
var given: Dictionary[String, String] = {}
## Text of each youth surname key, kept for youths who arrive later.
var youth_texts: Dictionary[String, String] = {}


## Names a new run: the player first, then every roster family in order. `texts` maps each
## surname key to its text; a missing key is used as its own text.
static func start(
	state: RunState,
	village: VillageBook,
	surname: String,
	generation_in: int,
	texts: Dictionary[String, String],
	book: NameBook = BOOK
) -> void:
	var names: RunNames = RunNames.new()
	names.active = true
	names.generation = generation_in
	names.player_surname = surname
	for key: String in village.youth_surnames:
		names.youth_texts[key] = texts.get(key, key)
	state.names = names
	var stream: RandomStream = state.streams.stream(RandomStreams.NAMING)
	names.given[PLAYER] = names._draw(stream, surname, book)
	for entry: RosterEntry in state.roster:
		var key: String = Roster.name_key(village, entry)
		names.given[entry.family_id] = names._draw(stream, texts.get(key, key), book)


## Returns the player's given name for this seed and generation, the same as start() draws.
static func player_given(
	run_seed: int, generation_in: int, surname: String, book: NameBook = BOOK
) -> String:
	var stream: RandomStream = RandomStream.new(
		RandomStreams.derive_seed(run_seed, RandomStreams.NAMING)
	)
	var names: RunNames = RunNames.new()
	names.generation = generation_in
	return names._draw(stream, surname, book)


## Gives a newly arrived youth a given name.
static func name_arrival(state: RunState, entry: RosterEntry, book: NameBook = BOOK) -> void:
	var names: RunNames = state.names
	if not names.active:
		return
	var surname: String = names.youth_texts.get(entry.name_key, entry.name_key)
	var stream: RandomStream = state.streams.stream(RandomStreams.NAMING)
	names.given[entry.family_id] = names._draw(stream, surname, book)


## Adds names to a saved checkpoint that has none, drawing as start() would from its seed
## and generation under the fallback surname. Writes the names and the naming stream's state
## into the checkpoint; a damaged checkpoint is left unnamed for the validator.
static func name_saved(
	checkpoint: Dictionary,
	village: VillageBook,
	texts: Dictionary[String, String],
	book: NameBook = BOOK
) -> void:
	var names: RunNames = RunNames.new()
	checkpoint["names"] = names.to_dict()
	var roster: Variant = checkpoint.get("roster")
	var streams: Variant = checkpoint.get("streams")
	if not RunIdentity.is_valid(checkpoint.get("identity")) or not roster is Array:
		return
	if not streams is Dictionary:
		return
	var saved: Dictionary = streams
	if not saved.get("states") is Dictionary:
		return
	var identity: RunIdentity = RunIdentity.from_dict(checkpoint["identity"])
	if not identity.is_full():
		return
	names.active = true
	names.player_surname = book.fallback_surname
	names.generation = identity.generation
	for key: String in village.youth_surnames:
		names.youth_texts[key] = texts.get(key, key)
	var run_seed: int = str(checkpoint.get("seed", "0")).to_int()
	var stream: RandomStream = RandomStream.new(
		RandomStreams.derive_seed(run_seed, RandomStreams.NAMING)
	)
	names.given[PLAYER] = names._draw(stream, names.player_surname, book)
	for found: Variant in roster:
		if not found is Dictionary:
			return
		var entry: Dictionary = found
		if not entry.get("family_id") is String:
			return
		var key: String = str(entry.get("name_key", ""))
		var family: FamilyDef = village.family(entry["family_id"])
		if key.is_empty() and family != null:
			key = family.name_key
		names.given[entry["family_id"]] = names._draw(stream, texts.get(key, key), book)
	var states: Dictionary = saved["states"]
	states[RandomStreams.NAMING] = stream.save_state()
	checkpoint["names"] = names.to_dict()


## True when the youth surname `key` has the same text as the player's surname, ignoring case.
func shares_player_surname(key: String) -> bool:
	if player_surname.is_empty():
		return false
	var text: String = youth_texts.get(key, key)
	return text.to_lower() == player_surname.to_lower()


## Returns the family's given name, or "" if it has none.
func given_name(family_id: String) -> String:
	return given.get(family_id, "")


## Returns the player's given name, or "" if unnamed.
func player_given_name() -> String:
	return given_name(PLAYER)


## Draws an unused name not blocked with `surname`, from the generation's pool and then the
## following pools; "" if every pool is exhausted.
func _draw(stream: RandomStream, surname: String, book: NameBook) -> String:
	var held: Array[String] = []
	held.assign(given.values())
	var first: int = book.pool_index(generation)
	for step: int in book.pools.size():
		var pool: NamePool = book.pools[(first + step) % book.pools.size()]
		var open: Array[String] = []
		for candidate: String in pool.names:
			if not held.has(candidate) and not book.blocked(surname, candidate):
				open.append(candidate)
		if not open.is_empty():
			return open[stream.next_int(0, open.size() - 1)]
	return ""


## Rebuilds the names from their save data.
static func from_dict(data: Dictionary) -> RunNames:
	var names: RunNames = RunNames.new()
	names.active = bool(data["active"])
	names.generation = int(data["generation"])
	names.player_surname = str(data["player_surname"])
	for key: String in data["given"]:
		names.given[key] = str(data["given"][key])
	for key: String in data["youth_texts"]:
		names.youth_texts[key] = str(data["youth_texts"][key])
	return names


## Returns the names as save data.
func to_dict() -> Dictionary:
	return {
		"active": active,
		"generation": generation,
		"player_surname": player_surname,
		"given": given.duplicate(),
		"youth_texts": youth_texts.duplicate(),
	}


## True when `value` has every field with the right type.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	if not data.get("active") is bool or not data.get("player_surname") is String:
		return false
	var number: Variant = data.get("generation")
	if not RunState.is_count(number):
		return false
	return _texts_valid(data.get("given")) and _texts_valid(data.get("youth_texts"))


## True when `value` is a map of strings to strings.
static func _texts_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var map: Dictionary = value
	for key: Variant in map:
		if not key is String or not map[key] is String:
			return false
	return true
