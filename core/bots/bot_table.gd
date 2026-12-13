class_name BotTable
extends RefCounted
## The rules and rank order a bot plays under. A table built with of_seat also holds every
## other seat's rules and orders, before and after a bomb in the trick. Tables are not
## modified after construction, so search threads may share one.

## The deciding seat's rules.
var rules: RuleSet
## The deciding seat's rank order: the position of each printed rank, low to high.
var rank_map: PackedByteArray
## The deciding seat's standings (Standing), used to key plays.
var standing: PackedByteArray
## The seat this table belongs to, or Seats.NONE when every seat plays the same.
var seat: int = Seats.NONE
## True when the current trick has had a bomb.
var bombed: bool = false

# Every seat's rules, order and standings, before a bomb at index seat and after one at
# COUNT + seat. Shared by tables derived from this one. Empty when all seats play alike.
var _seat_rules: Array[RuleSet] = []
var _maps: Array[PackedByteArray] = []
var _standings: Array[PackedByteArray] = []


func _init(seat_rules: RuleSet, seat_map: PackedByteArray) -> void:
	rules = seat_rules
	rank_map = seat_map
	standing = Standing.of(seat_map)


## Returns the table for seat `at` in the current round, knowing every seat. When all seats
## play under the same rules and order on both sides of a bomb, it holds no per-seat data.
static func of_seat(table: SeatRules, at: int) -> BotTable:
	var result: BotTable = BotTable.new(table.rules_for(at), table.map_for(at))
	result.standing = table.standing_for(at)
	var all_alike: bool = true
	for after_bomb: bool in [false, true]:
		for other: int in Seats.COUNT:
			result._seat_rules.append(table.rules_for(other))
			result._maps.append(table.map_in(other, after_bomb))
			result._standings.append(table.standing_in(other, after_bomb))
			all_alike = (
				all_alike
				and result._seat_rules.back() == result.rules
				and result._standings.back() == result.standing
			)
	if all_alike:
		result._seat_rules.clear()
		result._maps.clear()
		result._standings.clear()
		return result
	return result.as_seat(at, table.trick_bombed())


## Returns a copy that shares no mutable data, for use on another thread.
func copied() -> BotTable:
	var result: BotTable = BotTable.new(rules, rank_map.duplicate())
	result.standing = standing.duplicate()
	result.seat = seat
	result.bombed = bombed
	result._seat_rules = _seat_rules.duplicate()
	for index: int in _maps.size():
		result._maps.append(_maps[index].duplicate())
		result._standings.append(_standings[index].duplicate())
	return result


## Returns true when every seat plays under this seat's rules and order, bomb or not.
func is_uniform() -> bool:
	return _maps.is_empty()


## Returns seat `other`'s rank order for the trick as it stands.
func map_of(other: int) -> PackedByteArray:
	return rank_map if is_uniform() else _maps[_index(other, bombed)]


## Returns the table seat `other` plays under, before or after a bomb. Builds a new table
## on each call, so callers that ask often should keep the result.
func as_seat(other: int, after_bomb: bool) -> BotTable:
	if is_uniform():
		return self
	var index: int = _index(other, after_bomb)
	var result: BotTable = BotTable.new(_seat_rules[index], _maps[index])
	result.standing = _standings[index]
	result.seat = other
	result.bombed = after_bomb
	result._seat_rules = _seat_rules
	result._maps = _maps
	result._standings = _standings
	return result


static func _index(at: int, after_bomb: bool) -> int:
	return (Seats.COUNT if after_bomb else 0) + at
