class_name RecordedRollout
extends Rollout
## A Rollout that keeps every move it applies, in order, for comparing another
## implementation move for move. Started the way SearchReference.roll starts one.

## The moves applied so far, the searched candidate first.
var moves: Array[Pattern] = []
## The seat that went out, or Seats.NONE if the step limit ran out.
var winner: int = Seats.NONE


## Plays `move` on the deal `hands` from `position` to the end, as SearchReference.roll does.
static func played(
	position: BotPosition, hands: Array[PackedByteArray], move: Pattern
) -> RecordedRollout:
	var copies: Array[PackedByteArray] = []
	for hand: PackedByteArray in hands:
		copies.append(hand.duplicate())
	var view: SeatView = position.view
	var rollout: RecordedRollout = RecordedRollout.new(
		copies,
		view.public.landlord,
		position.seat,
		view.public.current_play,
		position.trick_owner(),
		position.passes_on_table(),
		position.table,
		position.config.rollout_config(),
		view.deck_counts
	)
	rollout.step(move)
	rollout.winner = rollout.play_out(position.config.weights.search_step_limit)
	return rollout


## Records `move`, then applies it.
func step(move: Pattern) -> void:
	moves.append(move)
	super(move)


## Returns 1 if `position`'s side won, else 0, as SearchReference.roll scores a rollout.
func result(position: BotPosition) -> int:
	var landlord_won: bool = winner == position.view.public.landlord
	return 1 if winner != Seats.NONE and landlord_won == position.is_landlord() else 0
