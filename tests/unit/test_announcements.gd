extends GdUnitTestSuite
## Card-count announcements fire exactly once per threshold crossing: a play leaving a seat
## at 2 or 1 cards announces it once, never twice for the same count, and no other play
## announces.

const SEED: int = 3808
const GAMES: int = 1000
const MAX_ACTIONS: int = 162

var _rules: RuleSet = RuleSet.default_rules()
var _map: PackedByteArray = Ranks.identity_map()


func test_every_crossing_announces_once_over_random_games() -> void:
	var stream: RandomStream = RandomStream.new(SEED)
	var problems: PackedStringArray = []
	var crossings: int = 0
	for game: int in GAMES:
		var cards: Array[CardInstance] = []
		cards.append_array(Deck.new().cards())
		var round_state: RoundState = RoundState.new(
			Dealer.deal(cards, stream), game % Seats.COUNT, SeatRules.uniform(_rules, _map)
		)
		crossings += _play_and_check(round_state, stream, problems)
	assert_array(problems).is_empty()
	assert_int(crossings).is_greater(GAMES)


## Plays one random game, checking each action's announcements. Returns the crossings.
func _play_and_check(
	round_state: RoundState, stream: RandomStream, problems: PackedStringArray
) -> int:
	var announced: Dictionary[String, bool] = {}
	var crossings: int = 0
	var actions: int = 0
	while not round_state.is_over() and actions < MAX_ACTIONS:
		actions += 1
		var seat: int = round_state.seat_to_act()
		var previous_count: int = round_state.remaining()[seat]
		var event_count: int = round_state.events().size()
		round_state.apply(_random_action(round_state, stream))
		var current_count: int = round_state.remaining()[seat]
		var expected: bool = current_count != previous_count and _rules.announces_at(current_count)
		var calls: Array[int] = _announcements(round_state, event_count)
		if expected:
			crossings += 1
			var key: String = "%d:%d" % [seat, current_count]
			if calls != [current_count] or announced.has(key):
				problems.append("seat %d at %d announced %s" % [seat, current_count, calls])
			announced[key] = true
		elif not calls.is_empty():
			problems.append("seat %d at %d announced %s unasked" % [seat, current_count, calls])
	return crossings


func _random_action(round_state: RoundState, stream: RandomStream) -> RoundAction:
	var moves: Array[Pattern] = round_state.legal_moves()
	var pick: int = stream.next_int(0, moves.size())
	if pick == moves.size() and round_state.current_play() == null:
		pick = 0
	if pick < moves.size():
		return round_state.action_for(moves[pick])
	return RoundAction.new(round_state.seat_to_act())


func _announcements(round_state: RoundState, first_event: int) -> Array[int]:
	var values: Array[int] = []
	for event: RoundEvent in round_state.events().slice(first_event):
		if event.type == RoundEvent.Type.ANNOUNCED:
			values.append(event.value)
	return values
