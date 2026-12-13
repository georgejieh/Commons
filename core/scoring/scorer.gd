class_name Scorer
extends RefCounted
## Scores a play as Grain × Rate × Zeal. Kickers do not score; Zeal starts at 1 and never
## falls below the data's minimum. Hooks adjust each figure in a fixed order.
## With wild cards, the reading (PlayPlacement) decides which cards are body or kicker.

## The scoring numbers from data, used when a caller gives none.
const DEFAULT_PARAMS: ScoreParams = preload("res://data/scoring/default_scoring.tres")
## Largest value the display can show. NaN and infinity clamp to it.
const MAX_SCORE: float = 1e300
## Every play's Zeal before hooks change it.
const STARTING_ZEAL: float = 1.0
## Divisor that turns a whole-number percent into a fraction.
const PERCENT: float = 100.0


## Scores a play through the stack's hooks. With `record`, each change is kept in the
## breakdown's trail.
static func score_play(
	cards: Array[CardInstance],
	pattern: Pattern,
	level: int,
	seat: int,
	is_landlord: bool,
	stack: ModifierStack,
	params: ScoreParams = DEFAULT_PARAMS,
	plays_before: int = 0,
	facts: PlayFacts = null,
	record: bool = false
) -> ScoreBreakdown:
	# Only a real play records changes.
	var trail: ScoreTrail = ScoreTrail.new() if record else null
	var breakdown: ScoreBreakdown = ScoreBreakdown.new()
	var play: PlayContext = PlayContext.new(seat, is_landlord, pattern, 0.0, 0.0, 1.0)
	play.plays_before = plays_before
	if facts != null:
		play.landlord = facts.landlord
		play.cards_left = facts.cards_left
		play.seat_plays = facts.seat_plays
		play.seat_grain = facts.seat_grain
		play.year = facts.year
	play.card_grain = params.card_grain
	var card_grain: float = _score_cards(cards, play, stack, params, trail, breakdown)
	stack.run_play_scored(play, trail)
	breakdown.stamps_resented = play.stamps_resented
	_total(card_grain + play.add_grain, play, level, params, breakdown)
	if trail != null:
		var base_rate: float = params.rate_for(pattern.type, HandLevels.FIRST_LEVEL)
		trail.finish(base_rate, params.rate_for(pattern.type, level), params.min_zeal)
		breakdown.trail = trail.steps
	return breakdown


## Returns a scored card's Grain before any hook: a Model card's `printed` Grain at the data's
## percent, a Sheaf card's with the data's Grain added.
static func marked_grain(card: CardInstance, printed: float, params: ScoreParams) -> float:
	match card.enhancement_id():
		CardInstance.MODEL:
			return printed * params.model_grain_percent / PERCENT
		CardInstance.SHEAF:
			return printed + params.sheaf_grain
	return printed


## Returns a hand's Rate at its level after a hook's `percent` of it (rounded up) and `cap`.
static func rate_after(level_rate: float, percent: int, cap: float) -> float:
	var rate: float = level_rate
	if percent != PERCENT:
		rate = ceilf(rate * percent / PERCENT)
	return minf(rate, cap)


## Returns the end-of-round multiplier for one side's score. Spring and anti-spring reward
## only the winning side.
static func round_multiplier(
	finish: RoundEvent.Finish,
	went_out_first: bool,
	side_won: bool,
	rules: RuleSet,
	params: ScoreParams = DEFAULT_PARAMS
) -> float:
	var multiplier: float = params.first_out_multiplier if went_out_first else 1.0
	if not side_won:
		return multiplier
	if finish == RoundEvent.Finish.SPRING:
		multiplier *= params.spring_multiplier
	elif finish == RoundEvent.Finish.ANTI_SPRING and rules.anti_spring_doubles():
		multiplier *= params.anti_spring_multiplier
	return multiplier


## Returns `score` times `multiplier`, kept in range.
static func round_total(score: float, multiplier: float) -> float:
	return clamp_score(score * multiplier)


## Returns the score limited to -MAX_SCORE..MAX_SCORE; NaN and infinity become MAX_SCORE.
static func clamp_score(value: float) -> float:
	if is_nan(value) or value > MAX_SCORE:
		return MAX_SCORE
	return maxf(value, -MAX_SCORE)


## Returns, per card in order, true when the reading puts it in the body, which scores Grain.
static func body_flags(cards: Array[CardInstance], pattern: Pattern) -> Array[bool]:
	var flags: Array[bool] = []
	for rank: int in PlayPlacement.stands_for(cards, pattern):
		flags.append(PlayPlacement.is_body(rank, pattern))
	return flags


## Scores the play's cards in play order: each body card's printed Grain, mark and card hooks.
## Fills the play's body and kicker cards and its Pennant Zeal, and lists scored Surplus cards
## on the breakdown. Returns the cards' Grain.
static func _score_cards(
	cards: Array[CardInstance],
	play: PlayContext,
	stack: ModifierStack,
	params: ScoreParams,
	trail: ScoreTrail,
	breakdown: ScoreBreakdown
) -> float:
	var body: Array[bool] = body_flags(cards, play.pattern)
	var body_cards: PackedByteArray = PackedByteArray()
	var kicker_cards: PackedByteArray = PackedByteArray()
	for index: int in cards.size():
		if body[index]:
			body_cards.append(cards[index].base_rank())
		else:
			kicker_cards.append(cards[index].base_rank())
	play.body_cards = body_cards
	play.kicker_cards = kicker_cards
	var grain: float = 0.0
	for index: int in cards.size():
		if not body[index]:
			continue
		var card: CardInstance = cards[index]
		var printed: float = params.card_grain[card.base_rank()]
		var base: float = marked_grain(card, printed, params)
		var enhancement: String = card.enhancement_id()
		if trail != null:
			trail.card(card.id(), printed)
			trail.mark(card.id(), enhancement, base - printed)
		if enhancement == CardInstance.PENNANT:
			play.add_zeal += params.pennant_zeal
			if trail != null:
				trail.mark_zeal(card.id(), enhancement, params.pennant_zeal)
		elif enhancement == CardInstance.SURPLUS:
			breakdown.surplus_cards.append(card.id())
		var context: CardContext = CardContext.new(play.seat, play.is_landlord, card, base)
		context.printed_grain = printed
		context.landlord = play.landlord
		stack.run_card_scored(context, trail)
		grain += context.grain
	play.grain = grain
	return grain


## Sets the breakdown's figures once the play hooks have run: Rate from the hand type's level,
## percent and cap, Zeal never below the data's floor, and the total.
static func _total(
	grain: float, play: PlayContext, level: int, params: ScoreParams, breakdown: ScoreBreakdown
) -> void:
	var level_rate: float = params.rate_for(play.pattern.type, level)
	var rate: float = rate_after(level_rate, play.rate_percent, INF)
	if rate > play.rate_cap:
		rate = play.rate_cap
	var zeal: float = maxf(params.min_zeal, (STARTING_ZEAL + play.add_zeal) * play.mul_zeal)
	breakdown.grain = clamp_score(grain)
	breakdown.rate = clamp_score(rate)
	breakdown.zeal = clamp_score(zeal)
	breakdown.total = clamp_score(grain * rate * zeal * play.total_scale)
