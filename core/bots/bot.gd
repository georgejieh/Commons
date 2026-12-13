class_name Bot
extends RefCounted
## Entry point for every bot decision: bid, play and declared need, each under a time
## budget. A bot sees its SeatView and the legal moves, never another hand. A config with a
## scripted villager is answered from its script.


## Returns true to claim the landlord seat. `counts` is the bot's dealt hand. The budget is
## unused because a bid is decided at once.
static func decide_bid(
	counts: PackedByteArray,
	is_grab: bool,
	is_last: bool,
	table: BotTable,
	config: BotConfig,
	_budget: BotBudget
) -> bool:
	if config.scripted != null:
		return config.scripted.bid()
	var points: float = BidPolicy.hand_points(counts, table, config.weights)
	return points >= BidPolicy.threshold(is_grab, is_last, config.weights) - config.ambition


## Returns the play for `legal` (from MoveGenerator); a pass only when following. A caller
## deciding many times under one table may pass a `decomposer` to share its memo.
static func decide_play(
	view: SeatView,
	legal: Array[Pattern],
	table: BotTable,
	config: BotConfig,
	budget: BotBudget,
	decomposer: HandDecomposer = null
) -> BotPlay:
	if config.scripted != null:
		return config.scripted.play(view, legal)
	legal = considered(legal)
	if legal.is_empty():
		return BotPlay.new(Pattern.pass_play(), BotRationale.Code.PASS_NOTHING_BEATS)
	if SlackPolicy.slacks(view, config):
		return SlackPolicy.choose(view, legal)
	if config.tier == BotConfig.Tier.EASY:
		return GreedyPolicy.choose(view, legal, table, config)
	var job: BotSearchJob = _job(view, legal, table, config, decomposer)
	if not config.searches():
		return job.fallback
	return ExpertSearch.run(job, budget)


## Returns the search job for one decision, so a runner can spread it over threads.
static func search_job(
	view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig
) -> BotSearchJob:
	legal = considered(legal)
	if SlackPolicy.slacks(view, config):
		var none: Array[Pattern] = []
		return BotSearchJob.new(null, none, SlackPolicy.choose(view, legal))
	return _job(view, legal, table, config)


## Returns the legal moves a bot weighs: all of them minus wild plays that are not lean
## (WildSupply.is_lean).
static func considered(legal: Array[Pattern]) -> Array[Pattern]:
	var kept: Array[Pattern] = []
	for move: Pattern in legal:
		if WildSupply.is_lean(move):
			kept.append(move)
	return legal if kept.size() == legal.size() or kept.is_empty() else kept


## Builds the job holding the policy's play and, for a searching bot, the candidates.
static func _job(
	view: SeatView,
	legal: Array[Pattern],
	table: BotTable,
	config: BotConfig,
	decomposer: HandDecomposer = null
) -> BotSearchJob:
	var scorer: CandidateScorer = CandidateScorer.new(
		view.own_counts, table, config.weights, config.type_bias, decomposer
	)
	var position: BotPosition = BotPosition.new(view, table, config, scorer)
	var play: BotPlay = _by_policy(position, legal)
	var candidates: Array[Pattern] = []
	if config.searches():
		candidates = legal
	return BotSearchJob.new(position, candidates, play)


static func _by_policy(position: BotPosition, legal: Array[Pattern]) -> BotPlay:
	if position.view.public.current_play == null:
		return LeadPolicy.choose(position, legal)
	return FollowPolicy.choose(position, legal)


## Returns the need the bot declares before a Commons split; a dishonest bot inflates it.
## The budget is unused because the decision is immediate.
static func declare_need(
	true_need: int, config: BotConfig, stream: RandomStream, _budget: BotBudget
) -> int:
	if config.scripted != null:
		return config.scripted.need(true_need)
	if stream.next_float() < config.honesty:
		return true_need
	var extra: int = roundi(true_need * config.lie_share)
	return true_need + maxi(extra, BotConfig.TABLE.lie_floor)


## Returns the card IDs the bot gives its teammate when the player calls Mutual Aid.
static func choose_gift(view: SeatView, table: BotTable, count: int) -> Array[int]:
	return AidChoice.choose(view, table.rank_map, count)


## Splits a hand into its fewest plays, for a view that groups cards.
static func suggest_groups(
	counts: PackedByteArray, table: BotTable, config: BotConfig
) -> Array[Pattern]:
	var search: HandDecomposer = HandDecomposer.new(
		table.rules, table.rank_map, config.weights.memo_cap
	)
	return search.decompose(counts).groups
