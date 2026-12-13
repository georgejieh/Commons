class_name SelfPlay
extends RefCounted
## Plays bots against each other under the real round rules. An illegal action is counted
## and replaced so one bad decision cannot end a run. Pass a clock to time decisions, and a
## decider to decide plays as the game's villagers do.

## Action limit per round; no legal round reaches it.
const MAX_ACTIONS: int = 1000


## Plays one round; `configs` has one entry per seat. `decide` takes the arguments of
## Bot.decide_play without the budget and returns a BotPlay; unset, every seat plays its
## tier's policy play.
static func play_round(
	deal: DealResult,
	landlord: int,
	configs: Array[BotConfig],
	table: SeatRules,
	clock: Callable = Callable(),
	decide: Callable = Callable()
) -> SelfPlayResult:
	var round_state: RoundState = RoundState.new(deal, landlord, table)
	var result: SelfPlayResult = SelfPlayResult.new()
	result.landlord = landlord
	result.cards_played.resize(Seats.COUNT)
	for _action: int in MAX_ACTIONS:
		if round_state.is_over():
			break
		_take_turn(round_state, configs, table, clock, decide, result)
	result.winner = round_state.winner()
	result.history = round_state.public_view().history
	return result


## Plays a deal twice with sides swapped: `first` as landlord against two `second`, then
## the reverse. Returns how many of the two games `first` won.
static func play_duplicate(
	deal: DealResult, first: BotConfig, second: BotConfig, table: SeatRules
) -> int:
	var as_landlord: Array[BotConfig] = [first, second, second]
	var as_peasants: Array[BotConfig] = [second, first, first]
	var wins: int = 0
	if play_round(deal, 0, as_landlord, table).landlord_won():
		wins += 1
	if not play_round(deal, 0, as_peasants, table).landlord_won():
		wins += 1
	return wins


## Runs bidding over a deal; each seat bids on its dealt hand, before the kitty.
static func bid_round(
	deal: DealResult, configs: Array[BotConfig], table: BotTable, first_seat: int
) -> Bidding:
	var bidding: Bidding = Bidding.new(first_seat)
	while bidding.phase() != Bidding.Phase.DONE:
		var seat: int = bidding.seat_to_act()
		var is_grab: bool = bidding.phase() == Bidding.Phase.GRABBING
		var claim: bool = Bot.decide_bid(
			deal.hands[seat].counts(),
			is_grab,
			bidding.is_last_to_act(),
			table,
			configs[seat],
			BotBudget.unlimited()
		)
		bidding.act(seat, claim)
	return bidding


## Deals one hand from a fresh standard deck, shuffled by `deal_seed`.
static func deal_from_seed(deal_seed: int) -> DealResult:
	return Dealer.deal(Deck.new().cards(), RandomStream.new(deal_seed))


## Returns true for a pass or a move in `legal`. The round treats a play it cannot find
## cards for as a pass, so harnesses must check.
static func is_offered(play: BotPlay, legal: Array[Pattern]) -> bool:
	if play.is_pass():
		return true
	for move: Pattern in legal:
		if move.equals(play.pattern):
			return true
	return false


static func _take_turn(
	round_state: RoundState,
	configs: Array[BotConfig],
	table: SeatRules,
	clock: Callable,
	decide: Callable,
	result: SelfPlayResult
) -> void:
	var seat: int = round_state.seat_to_act()
	var legal: Array[Pattern] = round_state.legal_moves()
	var seat_table: BotTable = BotTable.of_seat(table, seat)
	var started: int = clock.call() if clock.is_valid() else 0
	var view: SeatView = round_state.view_for(seat)
	var play: BotPlay
	if decide.is_valid():
		play = decide.call(view, legal, seat_table, configs[seat])
	else:
		play = Bot.decide_play(view, legal, seat_table, configs[seat], BotBudget.unlimited())
	if clock.is_valid():
		result.decision_usec.append(clock.call() - started)
		result.decision_seats.append(seat)
	result.decisions += 1
	_record(round_state, seat, play, result)
	var reason: RoundState.Reason = RoundState.Reason.DOES_NOT_BEAT
	if is_offered(play, legal):
		reason = round_state.apply(_action_for(round_state, play))
	if reason != RoundState.Reason.OK:
		result.illegal_actions += 1
		result.illegal_by_seat[seat] += 1
		var fallback: Pattern = legal[0] if not legal.is_empty() else Pattern.pass_play()
		round_state.apply(_action_for(round_state, BotPlay.new(fallback)))
		play = BotPlay.new(fallback)
	result.cards_played[seat] += play.pattern.card_count


static func _record(
	round_state: RoundState, seat: int, play: BotPlay, result: SelfPlayResult
) -> void:
	if play.is_pass():
		return
	if play.pattern.is_bomb():
		result.bombs[seat] += 1
	var owner_seat: int = round_state.trick_owner()
	if owner_seat != Seats.NONE:
		result.answers[seat * Seats.COUNT + owner_seat] += 1


static func _action_for(round_state: RoundState, play: BotPlay) -> RoundAction:
	if play.is_pass():
		return RoundAction.new(round_state.seat_to_act())
	return round_state.action_for(play.pattern)
