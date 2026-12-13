class_name SearchRequest
extends RefCounted
## Everything a searching villager needs to decide a play: the seat and copies of its view,
## legal moves, rules and config. It shares nothing with the live round, so a search may read
## it on another thread and cannot affect the run.

## The seat whose play is being decided.
var seat: int
## A copy of the seat's own view of the round.
var view: SeatView
## Copies of the moves the seat may legally make.
var legal: Array[Pattern] = []
## A copy of the rules the seat's bot reads.
var table: BotTable
## A copy of the seat's bot config.
var config: BotConfig


## `seat_view` must already be a copy (RoundState.view_for). The rest is copied here, except
## the RuleSet, which is never changed once built.
func _init(
	seat_index: int,
	seat_view: SeatView,
	moves: Array[Pattern],
	seat_table: BotTable,
	seat_config: BotConfig
) -> void:
	seat = seat_index
	view = seat_view
	for move: Pattern in moves:
		legal.append(move.copy())
	table = seat_table.copied()
	config = seat_config.copy()
