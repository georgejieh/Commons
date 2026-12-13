class_name ExpertPlay
extends RefCounted
## Plays Expert through ExpertRunner against Hard over seeded deals, each deal twice with
## sides swapped, and records how long each Expert decision took. Shared by the expert
## deadline and performance budget tools.

const LANDLORD: int = 0

## Number of Expert actions the round refused.
var illegal: int = 0
## Microseconds each Expert decision took.
var times: PackedInt64Array = PackedInt64Array()
## For each decision that searched: the samples it had (x) and those finished by the
## deadline (y).
var samples: Array[Vector2i] = []

var _rules: RuleSet = RuleSet.default_rules()
var _map: PackedByteArray = Ranks.identity_map()
var _table: SeatRules = SeatRules.uniform(_rules, _map)
var _bot_table: BotTable = BotTable.new(_rules, _map)
var _hard: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD)
var _expert: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT)


## Puts `count` wild ranks (0 to 2) in force for every seat, drawn from `deal_seed` the way
## the tournament draws them.
func use_wild(deal_seed: int, count: int) -> void:
	var params: RuleParams = RuleSet.DEFAULT_PARAMS.copy()
	params.wild_ranks = TournamentRun.wild_ranks_for(deal_seed, count)
	_rules = RuleSet.new(params)
	_table = SeatRules.uniform(_rules, _map)
	_bot_table = BotTable.new(_rules, _map)


## Returns how many of the deal's two games Expert won: once as the landlord, once as the
## peasants.
func expert_wins(deal: DealResult, limit_usec: int) -> int:
	var wins: int = 0
	if landlord_won(deal, [LANDLORD], limit_usec):
		wins += 1
	if not landlord_won(deal, [1, 2], limit_usec):
		wins += 1
	return wins


## Returns the 99th percentile of the decision times, in microseconds.
func p99_usec() -> int:
	var ordered: PackedInt64Array = times.duplicate()
	ordered.sort()
	return int(ToolStats.nearest_rank(PackedFloat64Array(Array(ordered)), 99))


## Returns a summary of how many samples the searched decisions finished by the deadline.
func samples_line() -> String:
	if samples.is_empty():
		return "no decision searched"
	var finished: int = 0
	var all_finished: int = 0
	var fewest: int = samples[0].y
	for counted: Vector2i in samples:
		finished += counted.y
		all_finished += 1 if counted.y == counted.x else 0
		fewest = mini(fewest, counted.y)
	return (
		"%d searched decisions: %.1f of %d samples finished on average, all in %d, fewest %d"
		% [samples.size(), float(finished) / samples.size(), samples[0].x, all_finished, fewest]
	)


## Plays `deal` with Expert in `expert_seats` (at `limit_usec` per decision) and Hard in the
## other seats. Returns true if the landlord's side won.
func landlord_won(deal: DealResult, expert_seats: Array[int], limit_usec: int) -> bool:
	var round_state: RoundState = RoundState.new(deal, LANDLORD, _table)
	while not round_state.is_over():
		var seat: int = round_state.seat_to_act()
		var legal: Array[Pattern] = round_state.legal_moves()
		var view: SeatView = round_state.view_for(seat)
		var play: BotPlay
		if seat in expert_seats:
			var started: int = Time.get_ticks_usec()
			var runner: ExpertRunner = ExpertRunner.new()
			play = runner.decide(view, legal, _bot_table, _expert, limit_usec)
			times.append(Time.get_ticks_usec() - started)
			if runner.sample_count() > 0:
				samples.append(Vector2i(runner.sample_count(), runner.finished_samples()))
		else:
			play = Bot.decide_play(view, legal, _bot_table, _hard, BotBudget.unlimited())
		var action: RoundAction = RoundAction.new(seat)
		if not play.is_pass():
			action = round_state.action_for(play.pattern)
		if (
			not SelfPlay.is_offered(play, legal)
			or round_state.apply(action) != RoundState.Reason.OK
		):
			illegal += 1
			return false
	return round_state.landlord_won()
