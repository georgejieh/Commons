class_name SearchDecision
extends RefCounted
## One Expert decision with a choice to search, built the way Bot.decide_play builds its
## search job: the position, the candidates and the sampled deals. Lets a tool play the
## rollouts itself and choose the play from their results.

## The decision's position, as the search reads it.
var position: BotPosition
## The plays the search weighs, the policy's own first.
var candidates: Array[Pattern] = []
## The sampled deals; each holds three hands of per-rank counts, in seat order.
var samples: Array[Array] = []
## The policy's play, kept when the search cannot decide.
var fallback: BotPlay


## Returns the decision `config` searches at `view`, or null when it has nothing to search
## or cannot deal the unseen cards.
static func of(
	view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig
) -> SearchDecision:
	var considered: Array[Pattern] = Bot.considered(legal)
	if considered.is_empty() or not config.searches() or SlackPolicy.slacks(view, config):
		return null
	var scorer: CandidateScorer = CandidateScorer.new(
		view.own_counts, table, config.weights, config.type_bias
	)
	var decision: SearchDecision = SearchDecision.new()
	decision.position = BotPosition.new(view, table, config, scorer)
	if view.public.current_play == null:
		decision.fallback = LeadPolicy.choose(decision.position, considered)
	else:
		decision.fallback = FollowPolicy.choose(decision.position, considered)
	decision.candidates = ExpertSearch.top_candidates(
		decision.position, considered, decision.fallback
	)
	if decision.candidates.size() < 2:
		return null
	for sample: int in config.search_samples():
		var dealt: Array[PackedByteArray] = ExpertSearch.deal_unseen(decision.position, sample)
		if dealt.is_empty():
			return null
		decision.samples.append(dealt)
	return decision


## Returns the hands of sample `sample`.
func hands(sample: int) -> Array[PackedByteArray]:
	var dealt: Array[PackedByteArray] = []
	dealt.assign(samples[sample])
	return dealt


## Returns ExpertSearch.roll for candidate `candidate` on sample `sample`: 1 for a win of
## the searching seat's side.
func roll(sample: int, candidate: int) -> int:
	return ExpertSearch.roll(position, hands(sample), candidates[candidate], BotBudget.unlimited())


## Returns the play BotSearchJob.best picks from `results`, one byte per sample and
## candidate, sample by sample.
func play_for(results: PackedByteArray) -> BotPlay:
	var wins: PackedInt32Array = PackedInt32Array()
	wins.resize(candidates.size())
	for index: int in results.size():
		wins[index % candidates.size()] += results[index]
	var weights: BotWeights = position.config.weights
	var finished: int = samples.size()
	if finished == 0 or finished < weights.expert_min_samples:
		return fallback
	var top: int = 0
	for index: int in wins.size():
		if wins[index] > wins[top]:
			top = index
	if not BotSearchJob.clears_margin(wins[top] - wins[0], finished, weights.expert_margin):
		return fallback
	return BotPlay.new(candidates[top], BotRationale.Code.SEARCHED)
