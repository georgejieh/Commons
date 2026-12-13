class_name SearchHabitualSeat
extends RefCounted
## Decides side B's plays for a SearchStrengthMatch by the native search's rollout policy: a
## Medium bot whose seat may have a lead habit, a liking per hand type for the group it leads,
## and plays by its config's weights and type bias. A tool can so seat a habitual Medium
## without a GDScript copy of the habit. The first decisions can be checked against
## Bot.decide_play: with no lead liking the native policy must play as Medium does.

## The extension method that returns the rollout policy's play.
const NATIVE_METHOD: String = "decide"
## Decisions compared with Bot.decide_play when checking.
const CHECKED_DECISIONS: int = 400
## Index of the play type in an encoded play.
const TYPE_INDEX: int = 0
## Index of the comparison key in an encoded play, which is not compared: a play is told by
## its reading and the cards it spends.
const KEY_INDEX: int = 4

## Decisions compared with Bot.decide_play.
var checked: int = 0
## Compared decisions on which the native policy with no lead liking played otherwise.
var differences: int = 0
## Decisions the native policy could not decide or decided with a play not among the legal
## moves; Bot.decide_play decides those.
var refused: int = 0

var _native: Object
var _lead_liking: PackedFloat32Array
var _check_left: int


## `native` is the extension's NativeSearch object and `lead_liking` the seat's liking per
## Pattern.Type, empty or zeros for none. With `check`, the first CHECKED_DECISIONS decisions
## are also decided with no lead liking and compared with Bot.decide_play.
func _init(native: Object, lead_liking: PackedFloat32Array, check: bool) -> void:
	_native = native
	_lead_liking = lead_liking
	_check_left = CHECKED_DECISIONS if check else 0


## Returns the play for the seat to act, as SearchStrengthMatch.decide_b asks: the native
## policy's play under `config`'s weights and type bias with the seat's lead liking.
func decide(round_state: RoundState, table: SeatRules, config: BotConfig) -> BotPlay:
	var seat: int = round_state.seat_to_act()
	var view: SeatView = round_state.view_for(seat)
	var legal: Array[Pattern] = round_state.legal_moves()
	var bot_table: BotTable = BotTable.of_seat(table, seat)
	var scorer: CandidateScorer = CandidateScorer.new(
		view.own_counts, bot_table, config.weights, config.type_bias
	)
	var position: BotPosition = BotPosition.new(view, bot_table, config, scorer)
	var none: Array[Pattern] = []
	var inputs: Array = [
		SearchEncoding.rules(bot_table),
		SearchEncoding.position(position, none),
		_hands(round_state)
	]
	if _check_left > 0:
		_check_left -= 1
		_check(inputs, config, view, legal, bot_table)
	var play: BotPlay = _native_play(inputs, config, _lead_liking, legal)
	if play == null:
		refused += 1
		return Bot.decide_play(view, legal, bot_table, config, BotBudget.unlimited())
	return play


func _check(
	inputs: Array, config: BotConfig, view: SeatView, legal: Array[Pattern], bot_table: BotTable
) -> void:
	checked += 1
	var plain: BotPlay = _native_play(inputs, config, PackedFloat32Array(), legal)
	var medium: BotPlay = Bot.decide_play(view, legal, bot_table, config, BotBudget.unlimited())
	var same: bool = (
		plain != null
		and plain.is_pass() == medium.is_pass()
		and (plain.is_pass() or plain.pattern.equals(medium.pattern))
	)
	if not same:
		differences += 1
		printerr("habitual seat decision %d: the native policy differs from Medium" % checked)


# The native policy's play among `legal` with `lead_liking`; null when the native search
# refuses the input or returns a play that is not legal. `inputs` holds the encoded rules,
# position and hands.
func _native_play(
	inputs: Array, config: BotConfig, lead_liking: PackedFloat32Array, legal: Array[Pattern]
) -> BotPlay:
	var encoded: PackedInt64Array = _native.call(
		NATIVE_METHOD, inputs[0], _weights(config, lead_liking), inputs[1], inputs[2]
	)
	if encoded.size() != SearchEncoding.PATTERN_LENGTH:
		return null
	if encoded[TYPE_INDEX] == Pattern.Type.PASS:
		return BotPlay.new(Pattern.pass_play())
	for move: Pattern in legal:
		if _same_play(SearchEncoding.pattern(move), encoded):
			return BotPlay.new(move)
	return null


# The weights with four tables for every seat: the type bias and the lead liking in the
# rollouts, and none in the replay, which `decide` does not play.
static func _weights(config: BotConfig, lead_liking: PackedFloat32Array) -> PackedFloat64Array:
	var biases: Array[PackedFloat32Array] = [config.type_bias, config.type_bias, config.type_bias]
	var likings: Array[PackedFloat32Array] = [lead_liking, lead_liking, lead_liking]
	var none: Array[PackedFloat32Array] = []
	var values: PackedFloat64Array = SearchEncoding.weights(config.weights)
	values.append_array(SearchEncoding.type_biases(biases))
	values.append_array(SearchEncoding.type_biases(none))
	values.append_array(SearchEncoding.type_biases(likings))
	values.append_array(SearchEncoding.type_biases(none))
	return values


static func _same_play(first: PackedInt64Array, second: PackedInt64Array) -> bool:
	for index: int in SearchEncoding.PATTERN_LENGTH:
		if index != KEY_INDEX and first[index] != second[index]:
			return false
	return true


static func _hands(round_state: RoundState) -> PackedByteArray:
	var hands: PackedByteArray = PackedByteArray()
	for seat: int in Seats.COUNT:
		hands.append_array(round_state.view_for(seat).own_counts)
	return hands
