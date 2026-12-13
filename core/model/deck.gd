class_name Deck
extends RefCounted
## A 54-card deck by slot: the rank and suit of the card in each slot ID. A new Deck is the
## standard deck: four suits of ranks 3 to 2, plus two jokers. The run's deck is one Deck,
## changed by exchanges that put another card in a slot. Suit only matters for scoring.
## Marks are not part of a slot; CardMarks keeps them by slot ID.

## Number of slots; every deck card's ID is below it.
const SIZE: int = 54
## Number of suits a non-joker card can have.
const SUITS: int = 4
## Slot of the small joker; exchanges never replace it.
const SMALL_JOKER_ID: int = 52
## Slot of the big joker; exchanges never replace it.
const BIG_JOKER_ID: int = 53
## Suit value of a joker, which has none.
const NO_SUIT: int = -1
## Value meaning no slot, for example an envelope pick that removes no deck card.
const NO_SLOT: int = -1
## Index of the rank in a saved slot's pair.
const RANK_AT: int = 0
## Index of the suit in a saved slot's pair.
const SUIT_AT: int = 1

var _ranks: PackedByteArray = PackedByteArray()
var _suits: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_ranks.resize(SIZE)
	_suits.resize(SIZE)
	for slot: int in SMALL_JOKER_ID:
		@warning_ignore("integer_division")
		_ranks[slot] = slot / SUITS
		_suits[slot] = slot % SUITS
	_ranks[SMALL_JOKER_ID] = Ranks.SMALL_JOKER
	_ranks[BIG_JOKER_ID] = Ranks.BIG_JOKER
	_suits[SMALL_JOKER_ID] = NO_SUIT
	_suits[BIG_JOKER_ID] = NO_SUIT


## Returns a deck with the saved slots replacing the standard cards. JSON keys are text, so
## slot IDs are parsed from strings.
static func from_dict(data: Dictionary) -> Deck:
	var deck: Deck = Deck.new()
	for key: Variant in data:
		var pair: Array = data[key]
		deck.replace(str(key).to_int(), int(pair[RANK_AT]), int(pair[SUIT_AT]))
	return deck


## Returns true when `value` has the saved shape: slot IDs below the jokers', each mapping
## to a rank from 3 to 2 and a suit.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	for key: Variant in data:
		var slot: int = str(key).to_int()
		if not str(key).is_valid_int() or slot < 0 or slot >= SMALL_JOKER_ID:
			return false
		if not data[key] is Array:
			return false
		var pair: Array = data[key]
		if pair.size() != 2:
			return false
		for part: Variant in pair:
			if not (part is int or part is float):
				return false
		if not Ranks.is_valid(int(pair[RANK_AT])) or int(pair[RANK_AT]) > Ranks.TWO:
			return false
		if int(pair[SUIT_AT]) < 0 or int(pair[SUIT_AT]) >= SUITS:
			return false
	return true


## Returns the slots that differ from the standard deck, each as [rank, suit]; an unchanged
## deck gives an empty dictionary.
func to_dict() -> Dictionary:
	var changed: Dictionary[String, Array] = {}
	for slot: int in changed_slots():
		changed[str(slot)] = [_ranks[slot], _suits[slot]]
	return changed


## Returns an independent deck with the same card in every slot.
func copy() -> Deck:
	var deck: Deck = Deck.new()
	deck._ranks = _ranks.duplicate()
	deck._suits = _suits.duplicate()
	return deck


## Returns the rank (a Ranks index) of the card in `slot`.
func rank_of(slot: int) -> int:
	return _ranks[slot]


## Returns the suit of the card in `slot`, or NO_SUIT for a joker.
func suit_of(slot: int) -> int:
	return _suits[slot]


## Returns a new, unmarked card for `slot`.
func card(slot: int) -> CardInstance:
	return CardInstance.new(slot, _ranks[slot], _suits[slot], CardInstance.Origin.DECK)


## Returns a new, unmarked card for every slot, in slot order.
func cards() -> Array[CardInstance]:
	var all: Array[CardInstance] = []
	for slot: int in SIZE:
		all.append(card(slot))
	return all


## Returns how many cards of each rank the deck holds.
func rank_counts() -> PackedByteArray:
	var counts: PackedByteArray = PackedByteArray()
	counts.resize(Ranks.COUNT)
	for slot: int in SIZE:
		counts[_ranks[slot]] += 1
	return counts


## Replaces the card in `slot` with one of `rank` and `suit`.
func replace(slot: int, rank: int, suit: int) -> void:
	_ranks[slot] = rank
	_suits[slot] = suit


## Returns the slots that differ from the standard deck, in slot order.
func changed_slots() -> Array[int]:
	var plain: Deck = Deck.new()
	var slots: Array[int] = []
	for slot: int in SIZE:
		if _ranks[slot] != plain._ranks[slot] or _suits[slot] != plain._suits[slot]:
			slots.append(slot)
	return slots
