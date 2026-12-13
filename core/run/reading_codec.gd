class_name ReadingCodec
extends RefCounted
## Encodes and validates a play's reading for saved commands whose cards can read more
## than one way, and validates a round's saved wild ranks. A reading is its type, main
## rank, chain length, card count and kicker ranks.

## Key a play's reading is saved under in a command.
const KEY: String = "reading"
## Fields of a saved reading; all are required.
const FIELDS: Array[String] = ["type", "main", "chain", "cards", "kickers"]
## Maximum number of wild ranks; each is a rank from 3 to 2.
const MAX_WILD_RANKS: int = 2
## Upper bound on cards in a play, plot copies included.
const MAX_CARDS: int = 64


## Encodes a reading as a map of FIELDS.
static func encode(reading: Pattern) -> Dictionary:
	return {
		"type": reading.type,
		"main": reading.main_rank,
		"chain": reading.chain_length,
		"cards": reading.card_count,
		"kickers": Array(reading.kicker_ranks),
	}


## Decodes a saved reading; returns null if invalid. Call is_valid first on file data.
static func decode(value: Variant) -> Pattern:
	if not is_valid(value):
		return null
	var data: Dictionary = value
	var kickers: PackedByteArray = PackedByteArray()
	for rank: Variant in data["kickers"]:
		kickers.append(int(rank))
	var main: int = int(data["main"])
	var type: Pattern.Type = int(data["type"]) as Pattern.Type
	return Pattern.new(type, main, int(data["chain"]), int(data["cards"]), kickers, main)


## True when `value` is a saved reading with all fields present and a Pattern-valid play.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	if data.size() != FIELDS.size():
		return false
	for field: String in FIELDS:
		if not data.has(field):
			return false
	var type: Variant = data["type"]
	if not RunState.is_whole(type) or type <= Pattern.Type.PASS or type >= Pattern.Type.size():
		return false
	if not _is_rank(data["main"]) or not data["kickers"] is Array:
		return false
	for whole: Variant in [data["chain"], data["cards"]]:
		if not RunState.is_whole(whole) or whole < 1 or whole > MAX_CARDS:
			return false
	for rank: Variant in data["kickers"]:
		if not _is_rank(rank):
			return false
	# Reject a chain past the top rank or kickers for every card; Pattern.counts() cannot
	# lay those out.
	var kickers: Array = data["kickers"]
	if int(data["main"]) + int(data["chain"]) > Ranks.COUNT:
		return false
	return kickers.size() < int(data["cards"])


## True when `value` is at most two distinct ranks from 3 to 2.
static func wild_ranks_valid(value: Variant) -> bool:
	if not value is Array:
		return false
	var ranks: Array = value
	if ranks.size() > MAX_WILD_RANKS:
		return false
	var seen: Dictionary[int, bool] = {}
	for rank: Variant in ranks:
		if not _is_rank(rank) or rank > Ranks.TWO or seen.has(int(rank)):
			return false
		seen[int(rank)] = true
	return true


static func _is_rank(value: Variant) -> bool:
	return RunState.is_whole(value) and Ranks.is_valid(int(value))
