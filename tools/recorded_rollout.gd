class_name RecordedRollout
extends Rollout
## A Rollout that keeps every move it applies, in order, for comparing another
## implementation move for move. Started the way ExpertSearch.roll starts one, or with a bonus
## per hand type for each seat, which that seat's rollout policy adds to every play it scores.

## The moves applied so far, the searched candidate first.
var moves: Array[Pattern] = []
## The seat that went out, or Seats.NONE if the step limit ran out.
var winner: int = Seats.NONE

# Each seat's bonus per Pattern.Type; empty when every seat plays the plain rollout config.
var _seat_biases: Array[PackedFloat32Array] = []
# The config every seat's decision reads, whose type bias is set for the seat to act.
var _policy_config: BotConfig
var _seat_to_act: int


## Plays `move` on the deal `hands` from `position` to the end, as ExpertSearch.roll does.
## With `seat_biases`, one row per seat indexed by Pattern.Type, each seat decides as the
## rollout config with its row as `type_bias`.
static func played(
	position: BotPosition,
	hands: Array[PackedByteArray],
	move: Pattern,
	seat_biases: Array[PackedFloat32Array] = []
) -> RecordedRollout:
	var copies: Array[PackedByteArray] = []
	for hand: PackedByteArray in hands:
		copies.append(hand.duplicate())
	var view: SeatView = position.view
	var config: BotConfig = position.config.rollout_config()
	var rollout: RecordedRollout = RecordedRollout.new(
		copies,
		view.public.landlord,
		position.seat,
		view.public.current_play,
		position.trick_owner(),
		position.passes_on_table(),
		position.table,
		config,
		view.deck_counts
	)
	rollout._seat_biases = seat_biases
	rollout._policy_config = config
	rollout._seat_to_act = position.seat
	rollout.step(move)
	rollout.winner = rollout.play_out(position.config.weights.search_step_limit)
	return rollout


## Records `move`, then applies it and gives the config the next seat's type bias.
func step(move: Pattern) -> void:
	moves.append(move)
	super(move)
	_seat_to_act = Seats.next(_seat_to_act)
	if not _seat_biases.is_empty():
		_policy_config.type_bias = _seat_biases[_seat_to_act]


## Returns 1 if `position`'s side won, else 0, as ExpertSearch.roll scores a rollout.
func result(position: BotPosition) -> int:
	var landlord_won: bool = winner == position.view.public.landlord
	return 1 if winner != Seats.NONE and landlord_won == position.is_landlord() else 0
