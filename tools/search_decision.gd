class_name SearchDecision
extends RefCounted
## One Expert decision searched the reference way: the policy's play, a pass when following
## and the best-scored moves the policy's gates leave open, each rolled out on the same
## sampled deals. Lets a tool play the rollouts itself through SearchReference and choose the
## play from their results.

## Candidate plays a decision weighs, the policy's own among them.
const CANDIDATES: int = 3
## Deals of the unseen cards each candidate is rolled out on.
const SAMPLES: int = 48
## Fewest samples on which a candidate may overturn the policy's play.
const FEWEST_SAMPLES: int = 12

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
	if (
		considered.is_empty()
		or not config.takes_stronger_plays()
		or SlackPolicy.slacks(view, config)
	):
		return null
	var scorer: CandidateScorer = CandidateScorer.new(view.own_counts, table, config.weights)
	var decision: SearchDecision = SearchDecision.new()
	decision.position = BotPosition.new(view, table, config, scorer)
	if view.public.current_play == null:
		decision.fallback = LeadPolicy.choose(decision.position, considered)
	else:
		decision.fallback = FollowPolicy.choose(decision.position, considered)
	decision.candidates = top_candidates(decision.position, considered, decision.fallback)
	if decision.candidates.size() < 2:
		return null
	for sample: int in SAMPLES:
		var dealt: Array[PackedByteArray] = SearchReference.deal_unseen(decision.position, sample)
		if dealt.is_empty():
			return null
		decision.samples.append(dealt)
	return decision


## Returns the candidates to search at position `at`: the policy's play first (so ties keep
## it), a pass when following, then the moves the policy's gates leave open, best scored first.
static func top_candidates(
	at: BotPosition, legal: Array[Pattern], policy_play: BotPlay
) -> Array[Pattern]:
	var top: Array[Pattern] = [policy_play.pattern]
	var moves: Array[Pattern] = legal
	if at.view.public.current_play != null:
		moves = FollowPolicy.open_moves(at, legal)
		_add_new(top, Pattern.pass_play())
	var scorer: CandidateScorer = at.scorer
	var ranked: Array[Pattern] = moves.duplicate()
	ranked.sort_custom(
		func(a: Pattern, b: Pattern) -> bool: return scorer.score_play(a) > scorer.score_play(b)
	)
	for move: Pattern in ranked:
		if top.size() >= CANDIDATES:
			break
		_add_new(top, move)
	return top


static func _add_new(moves: Array[Pattern], move: Pattern) -> void:
	for other: Pattern in moves:
		if other.equals(move):
			return
	moves.append(move)


## Returns the hands of sample `sample`.
func hands(sample: int) -> Array[PackedByteArray]:
	var dealt: Array[PackedByteArray] = []
	dealt.assign(samples[sample])
	return dealt


## Returns SearchReference.roll for candidate `candidate` on sample `sample`: 1 for a win of
## the searching seat's side.
func roll(sample: int, candidate: int) -> int:
	var hand_set: Array[PackedByteArray] = hands(sample)
	return SearchReference.roll(position, hand_set, candidates[candidate], BotBudget.unlimited())


## Returns the play the reference search picks from `results`, one byte per sample and
## candidate, sample by sample: the policy's, unless a candidate beats it by the margin.
func play_for(results: PackedByteArray) -> BotPlay:
	var wins: PackedInt32Array = PackedInt32Array()
	wins.resize(candidates.size())
	for index: int in results.size():
		wins[index % candidates.size()] += results[index]
	var weights: BotWeights = position.config.weights
	var finished: int = samples.size()
	if finished == 0 or finished < FEWEST_SAMPLES:
		return fallback
	var top: int = 0
	for index: int in wins.size():
		if wins[index] > wins[top]:
			top = index
	if not PlayRanking.clears_margin(wins[top] - wins[0], finished, weights.expert_margin):
		return fallback
	return BotPlay.new(candidates[top], BotRationale.Code.SEARCHED)
