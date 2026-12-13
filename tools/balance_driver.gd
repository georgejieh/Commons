class_name BalanceDriver
extends RefCounted
## Plays one full run through RunController: no profile, every unlock tier open, the Poor
## Peasants household. The Hard bot plays the player's cards; the strategy makes every other
## choice. Expert villagers search with no time limit, so a seed plays the same each time. A
## refused command, refused bot action, script error or run past the command limit fails
## the run, and the result names the failure.

const STRATEGIES: Array[String] = ["collective", "private", "mixed"]
const PARAMS: BalanceParams = preload("res://tools/balance_params.tres")
## The three wild-rank items, whose purchases the harness counts.
const WILD_ITEMS: Array[String] = ["model_worker", "mass_line", "industrialization"]

var result: BalanceResult = BalanceResult.new()
## Weights Expert villagers search with, from `sampling()`; null keeps the game's default.
var search_weights: BotWeights = null
## Save service the run is written to as it plays; null for no save.
var saves: SaveService = null

var _strategy: BalanceStrategy
var _params: BalanceParams
var _stake: int
var _errors: BalanceErrors
var _hard: BotConfig
var _controller: RunController
var _commands: int = 0
## Bids of the bidding under way, as (seat, claim).
var _bids: Array[Vector2i] = []
## Rank counts of the last hand dealt to the player, used to pick a rank to buy.
var _last_hand: PackedByteArray = PackedByteArray()
var _fresh_deal: bool = false
var _market_bought: int = 0
var _rerolled: bool = false
var _directive_bought: bool = false


## `errors`, when given, is the logger whose error count for this thread fails the run.
func _init(strategy: BalanceStrategy, stake: int = 0, errors: BalanceErrors = null) -> void:
	_strategy = strategy
	_params = PARAMS
	_stake = stake
	_errors = errors
	_last_hand.resize(Ranks.COUNT)


## Returns the strategy called `strategy_name`, or null if the harness has none by that name.
static func strategy_named(
	strategy_name: String, numbers: BalanceParams = PARAMS
) -> BalanceStrategy:
	match strategy_name:
		"collective":
			return BalanceCollective.new(numbers)
		"private":
			return BalancePrivate.new(numbers)
		"mixed":
			return BalanceMixed.new(numbers)
	return null


## Returns a copy of the bots' default weights in which Expert samples `samples` deals and
## needs at most that many finished. The shared default is not modified.
static func sampling(samples: int) -> BotWeights:
	var weights: BotWeights = BotConfig.DEFAULT_WEIGHTS.duplicate()
	weights.expert_samples = samples
	weights.expert_min_samples = mini(weights.expert_min_samples, samples)
	return weights


## Returns the controller a run plays through: no time limit on searches, and
## `search_weights` when set.
func new_controller() -> RunController:
	var controller: RunController = RunController.new()
	controller.live_search = false
	controller.search_weights = search_weights
	return controller


## Returns the request the harness starts every run with.
func request(seed_value: int) -> RunRequest:
	var run_request: RunRequest = RunRequest.new(RunRequest.FULL, seed_value, _params.start_time)
	run_request.household = _params.household
	run_request.stake = _stake
	run_request.writes_profile = false
	run_request.all_open = true
	return run_request


## Plays the run of `seed_value` to its end or its first failure, and returns the result.
func play(seed_value: int) -> BalanceResult:
	var began: int = Time.get_ticks_usec()
	result.seed_value = seed_value
	result.strategy = _strategy.name()
	result.stake = _stake
	_hard = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD, seed_value)
	if _errors != null:
		_errors.take()
	_controller = new_controller()
	_controller.event_emitted.connect(_on_event)
	if not _controller.start(request(seed_value), saves):
		_fail("the run did not start")
	while not result.failed() and _controller.awaiting() != RunController.AWAIT_RUN_OVER:
		if _commands >= _params.max_commands:
			_fail("no end within %d commands" % _params.max_commands)
			break
		_step()
	if _controller.has_run():
		_finish()
	if _errors != null and not result.failed():
		var logged_errors: String = _errors.take()
		if not logged_errors.is_empty():
			_fail(logged_errors)
	_controller.free()
	_controller = null
	result.seconds = (Time.get_ticks_usec() - began) / 1_000_000.0
	return result


func _finish() -> void:
	# The run loop counts the bot actions the round refused.
	var loop: RunLoop = _controller.run_loop()
	var refused: int = loop.refused_bot_actions
	if refused > 0:
		_fail("%d bot actions refused" % refused)
	result.finish(_controller.state_copy())


func _step() -> void:
	_remember_hand()
	match _controller.awaiting():
		RunController.AWAIT_BID:
			_bid()
		RunController.AWAIT_SWAP:
			_swap()
		RunController.AWAIT_OPENING:
			if not _use_campaign():
				_send("begin_round", _controller.begin_round())
		RunController.AWAIT_PLAY:
			if not _use_campaign():
				_play()
		RunController.AWAIT_NEED:
			_need()
		RunController.AWAIT_SET_OVER:
			_market_bought = 0
			_rerolled = false
			_directive_bought = false
			_send("finish_set", _controller.finish_set())
		RunController.AWAIT_STORE:
			_shop()
		RunController.AWAIT_REEDUCATION:
			_send("leave_reeducation", _controller.leave_reeducation())
		RunController.AWAIT_VILLAGER:
			# Not reached with live_search off; this waits for a villager's search to finish.
			_controller.settle_search()
		var other:
			_fail("the run awaits %d, which no command answers" % other)


func _send(command: String, reason: int) -> void:
	_commands += 1
	if reason != RunController.OK:
		_fail("%s refused (%d) at Year %d" % [command, reason, _year()])


func _fail(message: String) -> void:
	if result.failure.is_empty():
		result.failure = message


func _year() -> int:
	return _controller.state_copy().year if _controller.has_run() else 0


## Records the hand as first seen after a deal, for picking the rank of a Cadre purchase.
func _remember_hand() -> void:
	if not _fresh_deal:
		return
	var cards: Array[CardInstance] = _controller.table.player_cards()
	if cards.is_empty():
		return
	_last_hand = BalanceCards.counts(cards)
	_fresh_deal = false


func _bid() -> void:
	var bidding: Bidding = _bidding()
	var is_grab: bool = _controller.table.bid_holder() != Seats.NONE
	var is_last: bool = bidding != null and bidding.is_last_to_act()
	var bot_calls: bool = Bot.decide_bid(
		BalanceCards.counts(_controller.table.player_cards()),
		false,
		is_last,
		_controller.table.player_table(),
		_hard,
		BotBudget.unlimited()
	)
	var claim: bool = _strategy.bid(is_grab, bot_calls)
	if claim:
		if is_grab:
			result.grabs += 1
		else:
			result.calls += 1
	_send("bid", _controller.bid(claim))


## Rebuilds the bidding under way from the bids since the deal; null if it does not reach
## the player's turn.
func _bidding() -> Bidding:
	var first: int = RunLoop.PLAYER if _bids.is_empty() else _bids[0].x
	var bidding: Bidding = Bidding.new(first)
	for bid: Vector2i in _bids:
		bidding.act(bid.x, bid.y == 1)
	return bidding if bidding.seat_to_act() == RunLoop.PLAYER else null


func _swap() -> void:
	var hand_ids: Array[int] = []
	var plot_ids: Array[int] = []
	if _strategy.swaps():
		var plot: Array[CardInstance] = _controller.state_copy().inventory.plot
		var swap_pair: Array[Array] = BalanceStrategy.best_swap(
			_controller.table.player_cards(),
			plot,
			_controller.table.swap_limit(),
			_controller.table.player_table().rank_map
		)
		hand_ids.assign(swap_pair[0])
		plot_ids.assign(swap_pair[1])
	result.swapped_cards += hand_ids.size()
	_send("swap", _controller.swap(hand_ids, plot_ids))


func _play() -> void:
	var table: RunTableView = _controller.table
	var legal: Array[Pattern] = table.legal_moves()
	var bot_play: BotPlay = Bot.decide_play(
		table.seat_view(), legal, table.player_table(), _hard, BotBudget.unlimited()
	)
	if bot_play.is_pass() and not table.pass_refusal().is_empty():
		# Night Shift refuses the pass, so play the first legal move instead.
		_send("play", _controller.play(table.card_ids_for(legal[0])))
	elif bot_play.is_pass():
		_send("pass", _controller.pass_turn())
	else:
		# With a wild rank, send the play as the reading the bot chose.
		var reading: Pattern = null if table.wild_ranks().is_empty() else bot_play.pattern
		_send("play", _controller.play(table.card_ids_for(bot_play.pattern), reading))


func _need() -> void:
	var audit_faces: int = roundi(_controller.figures.audit_chance() * RunPools.AUDIT.die_sides)
	var fair_need: int = _controller.figures.base_need()
	var claim: int = _strategy.need(fair_need, RunStarter.DEMO_RUN.need_cap, audit_faces)
	result.max_need = maxi(result.max_need, claim)
	_send("declare_need", _controller.declare_need(claim))


## Uses the first held Campaign that the strategy wants and the run allows. Returns true if
## one was sent.
func _use_campaign() -> bool:
	var held: Array[String] = _controller.items.held_campaigns()
	for slot: int in held.size():
		if not _strategy.uses_campaign(held[slot]):
			continue
		if not BalanceWave.helps(held[slot], _controller.state_copy(), _params):
			continue
		if _controller.items.campaign_reason(slot, [], false) != RunController.CAMPAIGN_OK:
			continue
		var cards: Array[int] = _campaign_cards(slot, held[slot])
		if _controller.items.campaign_reason(slot, cards, true) != RunController.CAMPAIGN_OK:
			continue
		_send("campaign", _controller.campaign(slot, cards))
		return true
	return false


## Returns the cards to use a Campaign on: as many as it takes, the lowest cards for a
## Campaign that gives them away and the highest otherwise, each accepted by the run.
func _campaign_cards(slot: int, campaign_id: String) -> Array[int]:
	var picked_ids: Array[int] = []
	var max_cards: int = _controller.items.campaign_cards(campaign_id).y
	if max_cards == 0:
		return picked_ids
	var gives_cards: bool = _params.giving_campaigns.has(campaign_id)
	var rank_map: PackedByteArray = _controller.table.player_table().rank_map
	for card: CardInstance in BalanceCards.sorted(
		_controller.table.player_cards(), rank_map, gives_cards
	):
		if picked_ids.size() >= max_cards:
			break
		var candidate_ids: Array[int] = picked_ids.duplicate()
		candidate_ids.append(card.id())
		var reason: int = _controller.items.campaign_reason(slot, candidate_ids, true)
		if reason == RunController.CAMPAIGN_OK or reason == CampaignEffect.Reason.CARD_COUNT:
			picked_ids = candidate_ids
	return picked_ids


func _shop() -> void:
	var state: RunState = _controller.state_copy()
	var use: String = _shop_step(state)
	if use.is_empty():
		result.ledger.left_store(state.coupons)
		_send("leave_store", _controller.leave_store())
	else:
		result.ledger.shop_step(use, state.coupons, _controller.state_copy().coupons)


## Takes one step at the shops and returns what it was for, as BalanceLedger names it, or ""
## when the strategy is done there.
func _shop_step(state: RunState) -> String:
	var opened_shelf: EnvelopeShelf = _controller.store.opened_envelope()
	if opened_shelf != null:
		_send("envelope_pick", BalanceShop.keep_from(_controller, opened_shelf))
		return "envelopes"
	if _use_campaign():
		return "campaigns"
	var visit: BalanceVisit = BalanceShop.visit(_controller, state)
	visit.market_bought = _market_bought
	visit.rerolled = _rerolled
	visit.directive_bought = _directive_bought
	var offer: BalanceOffer = _strategy.purchase(visit)
	if offer != null:
		_bought(offer, state)
		var rank: int = BalanceCards.most_held(_rank_counts(state))
		if not offer.market or not _controller.items.needs_rank(offer.item_id):
			rank = Ranks.INVALID
		_send("buy", BalanceShop.buy(_controller, offer, rank))
		return BalanceLedger.category(offer)
	if _strategy.rerolls(visit):
		_rerolled = true
		result.rerolls += 1
		_send("market_reroll", _controller.market_reroll())
		return "rerolls"
	return ""


func _bought(offer: BalanceOffer, state: RunState) -> void:
	var item_id: String = offer.item_id
	if offer.kind == BalanceOffer.Kind.REFORM:
		item_id = _controller.store.reform_shelf().stock()[offer.slot]
	elif offer.kind == BalanceOffer.Kind.CAMPAIGN:
		item_id = _controller.store.campaign_shelf(offer.market).stock()[offer.slot]
	if WILD_ITEMS.has(item_id):
		result.wild_buys[item_id] = result.wild_buys.get(item_id, 0) + 1
	if BalanceWave.ITEMS.has(item_id):
		result.wave_buys[item_id] = result.wave_buys.get(item_id, 0) + 1
	if offer.kind == BalanceOffer.Kind.DIRECTIVE:
		_directive_bought = true
		result.directive_buys += 1
		return
	if not offer.market:
		result.store_buys += 1
		var coupons_left: int = state.coupons - offer.price
		result.store_floor = (
			coupons_left if result.store_floor < 0 else mini(result.store_floor, coupons_left)
		)
		return
	result.market_buys += 1
	_market_bought += 1
	result.market_buys_per_visit = maxi(result.market_buys_per_visit, _market_bought)
	if state.resentment >= _params.resentment_limit:
		result.market_buys_over_limit += 1


## Returns the rank counts the player holds: the last hand dealt plus the plot.
func _rank_counts(state: RunState) -> PackedByteArray:
	var counts: PackedByteArray = BalanceCards.counts(state.inventory.plot)
	for rank: int in Ranks.COUNT:
		counts[rank] += _last_hand[rank]
	return counts


func _on_event(event: RunEvent) -> void:
	result.ledger.heard(event, _controller)
	match event.type:
		RunEvent.Type.DEALT:
			_bids.clear()
			_fresh_deal = true
		RunEvent.Type.BID:
			_bids.append(Vector2i(event.seat, event.value))
		RunEvent.Type.LANDLORD_CHOSEN:
			if event.seat == RunLoop.PLAYER:
				result.landlord_rounds += 1
		RunEvent.Type.SET_ENDED:
			result.quotas_played += 1
			result.quotas_met += event.value
		RunEvent.Type.STARVED:
			result.starved += 1
		RunEvent.Type.CAMPAIGN_USED:
			result.campaigns_used += 1
			if event.text == WILD_ITEMS[0]:
				result.workers_used += 1
			if BalanceWave.ITEMS.has(event.text):
				result.wave_uses[event.text] = result.wave_uses.get(event.text, 0) + 1
		RunEvent.Type.WILD_RANKS:
			result.wild_draws += 1
		RunEvent.Type.RESENTMENT:
			if event.text in [Resentment.PRIVATE_PURCHASE, Resentment.PRIVATE_CADRE]:
				result.market_resentment += event.value
