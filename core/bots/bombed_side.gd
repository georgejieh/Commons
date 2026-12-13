class_name BombedSide
extends RefCounted
## The bot tables used to judge the bot's own bomb: its own and each opponent's once a
## bomb is in the trick.

## The seat's own table once a bomb is in the trick.
var own: BotTable
## The opponents' tables once a bomb is in the trick, one per distinct play style.
var rivals: Array[BotTable] = []


## Returns the bombed side of an unbombed trick for `seat` against `opponents`, or null
## when a bomb changes no seat's rules or order.
static func of(table: BotTable, seat: int, opponents: Array[int]) -> BombedSide:
	if table.is_uniform() or table.bombed:
		return null
	var side: BombedSide = BombedSide.new()
	side.own = table.as_seat(seat, true)
	for other: int in opponents:
		var rival: BotTable = table.as_seat(other, true)
		var is_known: bool = side.rivals.any(
			func(existing: BotTable) -> bool:
				return existing.rules == rival.rules and existing.standing == rival.standing
		)
		if not is_known:
			side.rivals.append(rival)
	return side
