class_name Pattern
extends RefCounted
## One legal play as ranks, with its comparison key fixed at construction. Ranks are base
## ranks; only the key uses the effective rank. The type and ranks are a reading of the
## cards spent, and `spent` holds the printed ranks only when a wild card substitutes.

## Play shapes, from a pass up to the rocket. Plays of one type compare by main rank.
enum Type {
	PASS,
	SINGLE,
	PAIR,
	TRIO,
	TRIO_SINGLE,
	TRIO_PAIR,
	STRAIGHT,
	PAIR_CHAIN,
	AIRPLANE,
	AIRPLANE_SINGLES,
	AIRPLANE_PAIRS,
	FOUR_TWO_SINGLES,
	FOUR_TWO_PAIRS,
	BOMB,
	ROCKET,
}

## Cards of one rank in a single.
const SINGLE_WIDTH: int = 1
## Cards of one rank in a pair, and in each rank of a pair chain.
const PAIR_WIDTH: int = 2
## Cards of one rank in a trio, and in each rank of an airplane.
const TRIO_WIDTH: int = 3
## Fewest cards of one rank that make a bomb, and the four of a four with two. With bigger
## bombs a bomb may hold more.
const MIN_BOMB_WIDTH: int = 4
## Bits the effective main rank takes at the bottom of a key.
const KEY_RANK_BITS: int = 8
## Bit position of the chain length in a key.
const KEY_CHAIN_SHIFT: int = 8
## Bit position of the card count in a key.
const KEY_COUNT_SHIFT: int = 16
## Bit position of the type in a key, above everything else.
const KEY_TYPE_SHIFT: int = 24
## Bit position of the type in an identity, above the packed counts.
const IDENTITY_TYPE_SHIFT: int = 60

## Shape of the play.
var type: Type
## Base rank of the play's body; for a chain, its lowest rank.
var main_rank: int
## Number of ranks the body spans; 1 when the play is not a chain.
var chain_length: int
## Number of cards the play spends.
var card_count: int
## Kicker ranks, sorted low to high.
var kicker_ranks: PackedByteArray
## Comparison key that orders plays of one shape by main rank. The shape is everything
## above KEY_RANK_BITS.
var key: int
## Printed rank counts of the cards spent, or empty when they equal the reading's counts
## (always so when no wild card substitutes).
var spent: PackedByteArray = PackedByteArray()
## True when the seat that played holds the main rank wild. Wild ranks can belong to one
## seat, so four of them are a pure-wild bomb by that seat's rules, whoever compares.
var main_wild: bool = false


func _init(
	pattern_type: Type,
	main: int,
	chain: int,
	cards: int,
	kickers: PackedByteArray,
	effective_main: int
) -> void:
	type = pattern_type
	main_rank = main
	chain_length = chain
	card_count = cards
	kicker_ranks = kickers
	key = (
		(type << KEY_TYPE_SHIFT)
		| (card_count << KEY_COUNT_SHIFT)
		| (chain_length << KEY_CHAIN_SHIFT)
		| effective_main
	)


## Returns the pattern of a pass: no cards and no rank.
static func pass_play() -> Pattern:
	return Pattern.new(Type.PASS, Ranks.INVALID, 0, 0, PackedByteArray(), 0)


## Returns an independent copy, so a view can never reach the round's own play.
func copy() -> Pattern:
	return rekeyed(effective_rank())


## Returns a copy compared at a new effective rank.
func rekeyed(effective_main: int) -> Pattern:
	var kickers: PackedByteArray = kicker_ranks.duplicate()
	var result: Pattern = Pattern.new(
		type, main_rank, chain_length, card_count, kickers, effective_main
	)
	result.spent = spent.duplicate()
	result.main_wild = main_wild
	return result


## Returns the key without its rank (type, card count and chain length).
func shape() -> int:
	return key >> KEY_RANK_BITS


## Returns the main rank the key compares, on the scale the play was read on.
func effective_rank() -> int:
	return key & ((1 << KEY_RANK_BITS) - 1)


## Returns true for a Bomb or the Rocket.
func is_bomb() -> bool:
	return type == Type.BOMB or type == Type.ROCKET


## Returns the number of cards per rank in the body.
func body_width() -> int:
	if chain_length == 0:
		return 0
	@warning_ignore("integer_division")
	return (card_count - kicker_ranks.size()) / chain_length


## Returns the rank counts of the reading: every card as the rank it stands for.
func counts() -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	result.resize(Ranks.COUNT)
	if type == Type.ROCKET:
		result[Ranks.SMALL_JOKER] = 1
		result[Ranks.BIG_JOKER] = 1
		return result
	var width: int = body_width()
	for offset: int in chain_length:
		result[main_rank + offset] = width
	for rank: int in kicker_ranks:
		result[rank] += 1
	return result


## Returns the printed rank counts of the cards the play spends, which leave the hand.
func spent_counts() -> PackedByteArray:
	return counts() if spent.is_empty() else spent.duplicate()


## Returns the fewest cards that stand in for a rank other than their own.
func stand_ins() -> int:
	if spent.is_empty():
		return 0
	var reading: PackedByteArray = counts()
	var total: int = 0
	for rank: int in Ranks.COUNT:
		total += maxi(0, reading[rank] - spent[rank])
	return total


## Returns an identity equal only for the same type and the same reading.
func identity() -> int:
	return CountKey.encode(counts()) | (type << IDENTITY_TYPE_SHIFT)


## Returns true for the same reading, whatever cards spend it and whichever scale (a seat's
## order or its standings) its key was read on.
func same_reading(other: Pattern) -> bool:
	return (
		shape() == other.shape() and main_rank == other.main_rank and identity() == other.identity()
	)


## Returns true for the same reading of the same cards.
func equals(other: Pattern) -> bool:
	return same_reading(other) and spent == other.spent


## Records whether the rules of the seat reading the play hold its main rank wild.
func read_under(rules: RuleSet) -> Pattern:
	main_wild = rules.is_wild(main_rank)
	return self


## Records the printed counts the play spends, kept only when they differ from the
## reading's counts.
func spend(printed: PackedByteArray) -> void:
	spent = PackedByteArray() if printed == counts() else printed.duplicate()
