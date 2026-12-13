class_name SearchStyle
extends RefCounted
## A villager's way of choosing from a ranking of its plays: a liking per hand type and, as a
## peasant, a cooperation times the play's room added to each play's win estimate, the place
## it takes in the order that gives, and a chance of taking a lower place, both only among
## plays whose estimate is close to the best. Choosing costs one sort of the plays.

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
## Worth added per unit of a peasant's play's room (the share of deals on which the landlord
## cannot beat the standing play without a bomb or the rocket and the partner owns it or
## can), in win-rate units; negative for spite, which prefers plays that leave the partner
## nothing to do.
var cooperation: float = 0.0


func _init(
	style_name: String,
	place: int,
	careless: float,
	reach: float,
	liked: Array[Pattern.Type],
	size: float,
	helping: float
) -> void:
	name = style_name
	slot = place
	wobble = careless
	band = reach
	cooperation = helping
	liking.resize(Pattern.Type.size())
	for type: Pattern.Type in liked:
		liking[type] = size


## Returns true when this villager likes plays of `play`'s type.
func likes(play: Pattern) -> bool:
	return liking[play.type] != 0.0


## Returns the hand types this villager likes.
func liked_types() -> Array[Pattern.Type]:
	var liked: Array[Pattern.Type] = []
	for type: int in liking.size():
		if liking[type] != 0.0:
			liked.append(type as Pattern.Type)
	return liked


## Returns a copy with `reach` as its band, `size` as the liking of every type it likes and
## `helping` as its cooperation.
func retuned(reach: float, size: float, helping: float) -> SearchStyle:
	return SearchStyle.new(name, slot, wobble, reach, liked_types(), size, helping)


## Returns the index in `plays` of the play taken. `plays` come in the ranking's order, best
## first, `estimates` holds each one's win estimate from 0 to 1, `rooms` each one's room from
## 0 to 1 (zeros for the landlord), `hand_size` the cards the seat holds, and `stream` rolls
## the wobble. A play that empties the hand is always taken, whatever the cooperation; a
## spiteful villager declining to go out would be the one exception, and no villager here
## makes it.
func choose(
	plays: Array[Pattern],
	estimates: PackedFloat64Array,
	rooms: PackedFloat64Array,
	hand_size: int,
	stream: RandomStream
) -> int:
	var careless: bool = stream.next_float() < wobble
	for index: int in plays.size():
		if plays[index].card_count == hand_size:
			return index
	var order: Array[int] = by_worth(plays, estimates, rooms)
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
## estimate plus the liking for the play's type plus the cooperation times its room; equal
## worth keeps the given order.
func by_worth(
	plays: Array[Pattern], estimates: PackedFloat64Array, rooms: PackedFloat64Array
) -> Array[int]:
	var worth: PackedFloat64Array = PackedFloat64Array()
	var order: Array[int] = []
	for index: int in plays.size():
		worth.append(estimates[index] + liking[plays[index].type] + cooperation * rooms[index])
		order.append(index)
	order.sort_custom(
		func(a: int, b: int) -> bool: return worth[a] > worth[b] or (worth[a] == worth[b] and a < b)
	)
	return order
