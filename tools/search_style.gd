class_name SearchStyle
extends RefCounted
## A villager's way of choosing from a ranking of its plays: a liking per hand type added to
## each play's win estimate, the place it takes in the order that gives, and a chance of
## taking a lower place, both only among plays whose estimate is close to the best. Choosing
## costs one sort of the plays.

## The villager's name in reports.
var name: String
## The place taken in the order by worth, 0 being the best; clamped to the plays in the band.
var slot: int = 0
## Chance, from 0 to 1, of taking a place below `slot`, drawn evenly from those below it in
## the band.
var wobble: float = 0.0
## How far below the best estimate, in win-rate units, a play's estimate may be for `slot`
## and `wobble` to reach it. The play first by worth is always in the band.
var band: float = 0.0
## Worth added to a play of each type, indexed by Pattern.Type, in win-rate units.
var liking: PackedFloat64Array = PackedFloat64Array()


func _init(
	style_name: String,
	place: int,
	careless: float,
	reach: float,
	liked: Array[Pattern.Type],
	size: float
) -> void:
	name = style_name
	slot = place
	wobble = careless
	band = reach
	liking.resize(Pattern.Type.size())
	for type: Pattern.Type in liked:
		liking[type] = size


## Returns true when this villager likes plays of `play`'s type.
func likes(play: Pattern) -> bool:
	return liking[play.type] != 0.0


## Returns the index in `plays` of the play taken. `plays` come in the ranking's order, best
## first, `estimates` holds each one's win estimate from 0 to 1, `hand_size` the cards the
## seat holds, and `stream` rolls the wobble. A play that empties the hand is always taken.
func choose(
	plays: Array[Pattern], estimates: PackedFloat64Array, hand_size: int, stream: RandomStream
) -> int:
	var careless: bool = stream.next_float() < wobble
	for index: int in plays.size():
		if plays[index].card_count == hand_size:
			return index
	var order: Array[int] = by_worth(plays, estimates)
	var lowest: float = Array(estimates).max() - band
	var within: Array[int] = [order[0]]
	for index: int in order.slice(1):
		if estimates[index] >= lowest:
			within.append(index)
	var place: int = clampi(slot, 0, within.size() - 1)
	if careless and place < within.size() - 1:
		place = stream.next_int(place + 1, within.size() - 1)
	return within[place]


## Returns the indexes of `plays` from the highest worth to the lowest, where worth is the
## estimate plus the liking for the play's type; equal worth keeps the given order.
func by_worth(plays: Array[Pattern], estimates: PackedFloat64Array) -> Array[int]:
	var worth: PackedFloat64Array = PackedFloat64Array()
	var order: Array[int] = []
	for index: int in plays.size():
		worth.append(estimates[index] + liking[plays[index].type])
		order.append(index)
	order.sort_custom(
		func(a: int, b: int) -> bool: return worth[a] > worth[b] or (worth[a] == worth[b] and a < b)
	)
	return order
