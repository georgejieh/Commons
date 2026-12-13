class_name SearchPositions
extends RefCounted
## Plays seeded deals with Expert against Hard under each variant of rules and table a
## rollout can meet, each deal twice: Expert as the landlord, then Expert as both peasants.
## Every Expert decision with a choice to search goes to a callback, which plays its
## rollouts and returns their results; the decision's play is chosen from them.

## Every variant, in the order the tools run them.
const VARIANTS: PackedStringArray = [
	"plain", "wild1", "wild2", "big_bombs", "deck", "seats", "household", "rules"
]
## The landlord's seat in every game.
const LANDLORD: int = 0
## Cadres held per deal in the "seats" variant, in turn: each entry a modifier id, the seat
## that holds it and, for a Cadre that remembers one, the rank it picked. They change rank
## orders (some only after a bomb, one so that two ranks tie) and chain lengths.
const SEAT_CADRES: Array[Array] = [
	[["inverted_order", 1], ["shock_brigade", 2]],
	[["cultural_revolution", 0], ["double_share_plough", 1]],
	[["promotion_of_the_masses", 2], ["criticism_meeting", 0], ["inverted_order", 0]],
	[["cultural_revolution", 1], ["shock_brigade", 0], ["promotion_of_the_masses", 1]],
	[["rehabilitation", 0, Ranks.FOUR], ["class_label", 2, Ranks.ACE], ["inverted_order", 0]],
]
## The player's purchases held by seat 0 in the "household" variant, in turn: its wild
## ranks, then the Cadres it holds. Industrialization (five or more of a kind is a bomb) is
## held in every row.
const HOUSEHOLD: Array[Array] = [
	[[Ranks.SEVEN], []],
	[[Ranks.SEVEN, Ranks.QUEEN], ["promotion_of_the_masses"]],
	[[Ranks.NINE], ["shock_brigade", "inverted_order"]],
]
## The ranks the "deck" variant's deck holds most and least of.
const DECK_MOST: int = Ranks.KING
const DECK_EMPTY: int = Ranks.THREE
const INDUSTRIALIZATION: String = "industrialization"
const MODIFIER_PATH: String = "res://data/modifiers/%s.tres"

## Number of actions the round refused.
var illegal: int = 0

var _hard: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD)


## Plays deal `deal_seed` of `variant` twice and hands every searched decision to
## `on_decision`, which takes a SearchDecision and returns its results as
## SearchDecision.play_for reads them. Returns false for an unknown variant.
func play_deal(variant: String, deal_seed: int, on_decision: Callable) -> bool:
	if not VARIANTS.has(variant):
		return false
	var expert: BotConfig = BotConfig.new(
		BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT, deal_seed
	)
	for expert_seats: Array[int] in [[LANDLORD] as Array[int], [1, 2] as Array[int]]:
		var table: SeatRules = table_for(variant, deal_seed)
		var round_state: RoundState = RoundState.new(deal_for(variant, deal_seed), LANDLORD, table)
		while not round_state.is_over():
			var seat: int = round_state.seat_to_act()
			var legal: Array[Pattern] = round_state.legal_moves()
			var config: BotConfig = expert if expert_seats.has(seat) else _hard
			var play: BotPlay = _decide(round_state, table, config, on_decision)
			var action: RoundAction = RoundAction.new(seat)
			if not play.is_pass():
				action = round_state.action_for(play.pattern)
			if (
				not SelfPlay.is_offered(play, legal)
				or round_state.apply(action) != RoundState.Reason.OK
			):
				illegal += 1
				break
	return true


## Returns how many deals to play of `variant` when asked for `deals`: at least one per
## table the variant cycles through, so each is met.
static func deal_count(variant: String, deals: int) -> int:
	match variant:
		"seats":
			return maxi(deals, SEAT_CADRES.size())
		"household":
			return maxi(deals, HOUSEHOLD.size())
	return deals


## Returns the seat rules of `variant` for the deal.
static func table_for(variant: String, deal_seed: int) -> SeatRules:
	match variant:
		"wild1":
			return _uniform(_params(TournamentRun.wild_ranks_for(deal_seed, 1), false))
		"wild2":
			return _uniform(_params(TournamentRun.wild_ranks_for(deal_seed, 2), false))
		"big_bombs":
			return _uniform(_params(TournamentRun.wild_ranks_for(deal_seed, 2), true))
		"deck":
			var none: Array[int] = []
			return _uniform(_params(none, true))
		"seats":
			var stack: ModifierStack = ModifierStack.new()
			for held: Array in SEAT_CADRES[deal_seed % SEAT_CADRES.size()]:
				var memo: CadreMemo = null
				if held.size() > 2:
					memo = CadreMemo.new()
					memo.put(CadreMemo.RANK, held[2])
				stack.add(ResourceLoader.load(MODIFIER_PATH % held[0]), held[1], memo)
			return SeatRules.new(stack)
		"household":
			return _household(HOUSEHOLD[deal_seed % HOUSEHOLD.size()])
		"rules":
			return _uniform(_alternate_params(TournamentRun.wild_ranks_for(deal_seed, 1)))
	return _uniform(RuleSet.DEFAULT_PARAMS.copy())


## Returns the deal for `variant`: a shuffled standard deck, or for "deck" a deck holding
## eight Kings and no 3s.
static func deal_for(variant: String, deal_seed: int) -> DealResult:
	if variant != "deck":
		return SelfPlay.deal_from_seed(deal_seed)
	var deck: Deck = Deck.new()
	var spare: Array[int] = []
	for slot: int in Deck.SMALL_JOKER_ID:
		if deck.rank_of(slot) == DECK_EMPTY:
			spare.append(slot)
	for slot: int in Deck.SMALL_JOKER_ID:
		if deck.rank_of(slot) == Ranks.SEVEN:
			spare.append(slot)
	while deck.rank_counts()[DECK_MOST] < RunDefaults.PARAMS.deck_rank_most:
		var slot: int = spare.pop_front()
		deck.replace(slot, DECK_MOST, deck.rank_counts()[DECK_MOST] % Deck.SUITS)
	for slot: int in spare:
		if deck.rank_of(slot) == DECK_EMPTY:
			deck.replace(slot, Ranks.SEVEN, slot % Deck.SUITS)
	return Dealer.deal(deck.cards(), RandomStream.new(deal_seed))


func _decide(
	round_state: RoundState, table: SeatRules, config: BotConfig, on_decision: Callable
) -> BotPlay:
	var seat: int = round_state.seat_to_act()
	var legal: Array[Pattern] = round_state.legal_moves()
	var view: SeatView = round_state.view_for(seat)
	var bot_table: BotTable = BotTable.of_seat(table, seat)
	var decision: SearchDecision = SearchDecision.of(view, legal, bot_table, config)
	if decision == null:
		return Bot.decide_play(view, legal, bot_table, config, BotBudget.unlimited())
	var results: PackedByteArray = on_decision.call(decision)
	return decision.play_for(results)


static func _uniform(params: RuleParams) -> SeatRules:
	return SeatRules.uniform(RuleSet.new(params), Ranks.identity_map())


static func _params(wild: Array[int], big_bombs: bool) -> RuleParams:
	var params: RuleParams = RuleSet.DEFAULT_PARAMS.copy()
	params.wild_ranks = wild
	params.five_plus_is_bomb = big_bombs
	return params


# Every rule the game's data never changes, set the other way, and shorter chains: these
# rules are data, so the port must follow them too.
static func _alternate_params(wild: Array[int]) -> RuleParams:
	var params: RuleParams = _params(wild, true)
	params.min_straight_length = 4
	params.min_pair_chain_length = 2
	params.two_may_chain = true
	params.single_wings_may_pair = false
	params.joker_or_two_may_be_wing = false
	params.rocket_may_be_kicker = true
	params.four_two_singles_may_share_rank = true
	params.rocket_above_wild_bomb = false
	return params


static func _household(row: Array) -> SeatRules:
	var stack: ModifierStack = ModifierStack.new()
	for modifier_id: String in row[1]:
		stack.add(ResourceLoader.load(MODIFIER_PATH % modifier_id), 0)
	var state: RunState = RunState.new(1)
	state.reforms.assign([INDUSTRIALIZATION])
	for rule: ActiveModifier in RunReforms.table_rules(state, 0):
		stack.add_entry(rule)
	var table: SeatRules = SeatRules.new(stack)
	var wild: Array[int] = []
	wild.assign(row[0])
	table.set_wild_ranks(wild, 0)
	return table
