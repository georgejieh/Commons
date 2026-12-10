extends GdUnitTestSuite
## Landlord's Ledger through the real Scorer: while its holder is landlord, each kitty card
## in a play's body scores its own Grain twice, and nothing else does. A card is the
## kitty's by its own ID, so a second copy of its rank and suit is not; a kicker scores no
## Grain, so a kitty kicker gains nothing; a wild kitty card in the body doubles its
## printed Grain and a Model or Sheaf one its marked Grain; another Cadre's flat Grain on
## the same card is not doubled, whichever runs first; and the holder as a peasant gains
## nothing. The trail names each doubling as the Ledger's, on its card, under its label.

const LEDGER: ModifierDef = preload("res://data/modifiers/landlords_ledger.tres")
const RED_BANNER: ModifierDef = preload("res://data/modifiers/red_banner.tres")
const HOLDER: int = 0
const SPADE: int = 0
const HEART: int = 1
const CLUB: int = 2
const DIAMOND: int = 3

var _params: ScoreParams = Scorer.DEFAULT_PARAMS
var _map: PackedByteArray = Ranks.identity_map()


func _card(rank: int, suit: int) -> CardInstance:
	return Deck.new().card(rank * Deck.SUITS + suit)


## A deal whose kitty is these cards and whose hands hold none of them.
func _deal(kitty: Array[CardInstance]) -> DealResult:
	var deal: DealResult = DealResult.new()
	for _seat: int in Seats.COUNT:
		deal.hands.append(Hand.new())
	deal.kitty = kitty
	return deal


## The Ledger, held by seat 0, over deal; other Cadres before or after it in slot order.
func _stack(
	deal: DealResult, ahead: Array[ModifierDef] = [], behind: Array[ModifierDef] = []
) -> ModifierStack:
	var stack: ModifierStack = ModifierStack.new()
	for definition: ModifierDef in ahead:
		stack.add(definition, HOLDER)
	stack.add(LEDGER, HOLDER)
	for definition: ModifierDef in behind:
		stack.add(definition, HOLDER)
	stack.run_on_deal(DealContext.new(HOLDER, deal, RandomStream.new(1)))
	return stack


func _pattern(cards: Array[CardInstance], rules: RuleSet = RuleSet.default_rules()) -> Pattern:
	return RoundScript.classify(cards, rules, _map).pattern


func _score(
	cards: Array[CardInstance], pattern: Pattern, stack: ModifierStack, landlord: bool = true
) -> ScoreBreakdown:
	return Scorer.score_play(cards, pattern, 1, HOLDER, landlord, stack, _params, 0, null, true)


## The Grain the Ledger should add: each body card from the kitty's own Grain, once more.
func _kitty_grain(cards: Array[CardInstance], pattern: Pattern, kitty: Array[int]) -> float:
	var extra: float = 0.0
	var body: Array[bool] = Scorer.body_flags(cards, pattern)
	for index: int in cards.size():
		var card: CardInstance = cards[index]
		if body[index] and kitty.has(card.id()):
			extra += Scorer.marked_grain(card, _params.card_grain[card.base_rank()], _params)
	return extra


## The IDs of the cards the trail says the Ledger doubled, each with what it added.
func _doubled(breakdown: ScoreBreakdown) -> Dictionary[int, float]:
	var found: Dictionary[int, float] = {}
	for step: ScoreStep in breakdown.trail:
		if step.source_id == LEDGER.id:
			found[step.card_id] = step.value
			assert_str(step.label_key).is_equal(LEDGER.step_key)
	return found


func _ids(cards: Array[CardInstance]) -> Array[int]:
	var ids: Array[int] = []
	for card: CardInstance in cards:
		ids.append(card.id())
	return ids


## Scores cards with and without the Ledger and checks the arithmetic: the Grain rises by
## the kitty body cards' own Grain, the total is that Grain at the same Rate and Zeal, and
## the trail names exactly those cards. Returns the Grain the Ledger added.
func _check(cards: Array[CardInstance], pattern: Pattern, kitty: Array[CardInstance]) -> float:
	var plain: ScoreBreakdown = _score(cards, pattern, ModifierStack.new())
	var held: ScoreBreakdown = _score(cards, pattern, _stack(_deal(kitty)))
	var extra: float = _kitty_grain(cards, pattern, _ids(kitty))
	assert_float(held.grain).is_equal_approx(plain.grain + extra, 1e-9)
	assert_float(held.rate).is_equal(plain.rate)
	assert_float(held.zeal).is_equal(plain.zeal)
	assert_float(held.total).is_equal_approx((plain.grain + extra) * plain.rate * plain.zeal, 1e-9)
	var doubled: Dictionary[int, float] = _doubled(held)
	var body: Array[bool] = Scorer.body_flags(cards, pattern)
	var expected: Array[int] = []
	for index: int in cards.size():
		if body[index] and _ids(kitty).has(cards[index].id()):
			expected.append(cards[index].id())
			var card: CardInstance = cards[index]
			var own: float = Scorer.marked_grain(
				card, _params.card_grain[card.base_rank()], _params
			)
			assert_float(doubled.get(card.id(), 0.0)).is_equal_approx(own, 1e-9)
	assert_array(doubled.keys()).contains_exactly_in_any_order(expected)
	return extra


func test_a_kitty_card_played_alone_scores_its_grain_twice() -> void:
	var nine: CardInstance = _card(Ranks.NINE, SPADE)
	var cards: Array[CardInstance] = [nine]
	var extra: float = _check(cards, _pattern(cards), cards)
	assert_float(extra).is_equal(float(_params.card_grain[Ranks.NINE]))


func test_only_the_kitty_cards_of_a_pair_trio_straight_and_bomb_double() -> void:
	var kitty: Array[CardInstance] = [
		_card(Ranks.NINE, HEART), _card(Ranks.FIVE, CLUB), _card(Ranks.KING, DIAMOND)
	]
	var pair: Array[CardInstance] = [_card(Ranks.NINE, SPADE), kitty[0]]
	var trio: Array[CardInstance] = [_card(Ranks.NINE, SPADE), kitty[0], _card(Ranks.NINE, CLUB)]
	var straight: Array[CardInstance] = [
		_card(Ranks.THREE, SPADE),
		_card(Ranks.FOUR, SPADE),
		kitty[1],
		_card(Ranks.SIX, SPADE),
		_card(Ranks.SEVEN, SPADE),
	]
	var bomb: Array[CardInstance] = [
		_card(Ranks.NINE, SPADE), kitty[0], _card(Ranks.NINE, CLUB), _card(Ranks.NINE, DIAMOND)
	]
	for cards: Array[CardInstance] in [pair, trio, straight, bomb]:
		var pattern: Pattern = _pattern(cards)
		assert_object(pattern).is_not_null()
		var extra: float = _check(cards, pattern, kitty)
		var one: CardInstance = kitty[1] if cards == straight else kitty[0]
		assert_float(extra).is_equal(float(_params.card_grain[one.base_rank()]))
	var two: Array[CardInstance] = [_card(Ranks.KING, SPADE), kitty[2]]
	assert_float(_check(two, _pattern(two), kitty)).is_equal(float(_params.card_grain[Ranks.KING]))


func test_a_kitty_card_played_as_a_kicker_gains_nothing() -> void:
	var kicker: CardInstance = _card(Ranks.ACE, HEART)
	var cards: Array[CardInstance] = [
		_card(Ranks.NINE, SPADE), _card(Ranks.NINE, HEART), _card(Ranks.NINE, CLUB), kicker
	]
	var pattern: Pattern = _pattern(cards)
	assert_int(pattern.type).is_equal(Pattern.Type.TRIO_SINGLE)
	var kitty: Array[CardInstance] = [kicker, _card(Ranks.THREE, SPADE), _card(Ranks.FOUR, SPADE)]
	assert_float(_check(cards, pattern, kitty)).is_equal(0.0)
	# A kitty card in the trio's body still doubles beside a kitty kicker.
	kitty[1] = cards[1]
	assert_float(_check(cards, pattern, kitty)).is_equal(float(_params.card_grain[Ranks.NINE]))


func test_only_the_kitty_copy_of_a_duplicated_card_doubles() -> void:
	# The deck stall can leave two cards of one rank and suit (ADR 0042): each is its own
	# slot, so its own ID.
	var deck: Deck = Deck.new()
	var slot: int = Ranks.FIVE * Deck.SUITS + DIAMOND
	deck.replace(slot, Ranks.NINE, SPADE)
	var hand_copy: CardInstance = deck.card(Ranks.NINE * Deck.SUITS + SPADE)
	var kitty_copy: CardInstance = deck.card(slot)
	assert_int(kitty_copy.base_rank()).is_equal(hand_copy.base_rank())
	assert_int(kitty_copy.suit()).is_equal(hand_copy.suit())
	var cards: Array[CardInstance] = [hand_copy, kitty_copy]
	var kitty: Array[CardInstance] = [kitty_copy]
	assert_float(_check(cards, _pattern(cards), kitty)).is_equal(
		float(_params.card_grain[Ranks.NINE])
	)
	var held: ScoreBreakdown = _score(cards, _pattern(cards), _stack(_deal(kitty)))
	assert_array(_doubled(held).keys()).contains_exactly([kitty_copy.id()])


func test_a_wild_kitty_card_doubles_its_printed_grain_in_the_body_only() -> void:
	var sevens: RuleSet = WildReference.rules([Ranks.SEVEN] as Array[int], false)
	var wild: CardInstance = _card(Ranks.SEVEN, HEART)
	var nines: Array[CardInstance] = [_card(Ranks.NINE, SPADE), _card(Ranks.NINE, CLUB), wild]
	var trio: Pattern = null
	for reading: Pattern in CardSelection.readings(nines, sevens, _map):
		if reading.type == Pattern.Type.TRIO:
			trio = reading
	assert_object(trio).is_not_null()
	var kitty: Array[CardInstance] = [wild]
	assert_float(_check(nines, trio, kitty)).is_equal(float(_params.card_grain[Ranks.SEVEN]))
	# Read as the kicker of three 9s, the wild seven scores nothing, so neither does the Ledger.
	var four: Array[CardInstance] = [
		_card(Ranks.NINE, SPADE), _card(Ranks.NINE, CLUB), _card(Ranks.NINE, DIAMOND), wild
	]
	var with_kicker: Pattern = null
	for reading: Pattern in CardSelection.readings(four, sevens, _map):
		if reading.type == Pattern.Type.TRIO_SINGLE and reading.main_rank == Ranks.NINE:
			with_kicker = reading
	assert_object(with_kicker).is_not_null()
	assert_float(_check(four, with_kicker, kitty)).is_equal(0.0)


func test_a_marked_kitty_card_doubles_its_marked_grain() -> void:
	var model: CardInstance = _card(Ranks.TEN, HEART)
	model.set_enhancement(CardInstance.MODEL)
	var sheaf: CardInstance = _card(Ranks.TEN, CLUB)
	sheaf.set_enhancement(CardInstance.SHEAF)
	var cards: Array[CardInstance] = [model, sheaf]
	var kitty: Array[CardInstance] = [model, sheaf]
	var printed: float = float(_params.card_grain[Ranks.TEN])
	var expected: float = (
		printed * _params.model_grain_percent / Scorer.PERCENT + printed + _params.sheaf_grain
	)
	assert_float(_check(cards, _pattern(cards), kitty)).is_equal_approx(expected, 1e-9)


func test_the_holder_as_a_peasant_gains_nothing() -> void:
	var nine: CardInstance = _card(Ranks.NINE, SPADE)
	var cards: Array[CardInstance] = [nine]
	var plain: ScoreBreakdown = _score(cards, _pattern(cards), ModifierStack.new(), false)
	var held: ScoreBreakdown = _score(cards, _pattern(cards), _stack(_deal(cards)), false)
	assert_float(held.total).is_equal(plain.total)
	assert_bool(_doubled(held).is_empty()).is_true()


func test_another_cadres_flat_grain_on_a_kitty_card_is_not_doubled_in_either_order() -> void:
	# Red Banner adds flat Grain to hearts: the Ledger doubles the card's own Grain only, so
	# the order the two are held in changes nothing (CardContext.own_grain).
	var heart: CardInstance = _card(Ranks.NINE, HEART)
	var cards: Array[CardInstance] = [heart]
	var deal: DealResult = _deal(cards)
	var banner: Array[ModifierDef] = [RED_BANNER]
	var none: Array[ModifierDef] = []
	var first: ScoreBreakdown = _score(cards, _pattern(cards), _stack(deal, banner, none))
	var last: ScoreBreakdown = _score(cards, _pattern(cards), _stack(deal, none, banner))
	var own: float = float(_params.card_grain[Ranks.NINE])
	var flat: float = float(RED_BANNER.parameters["grain"])
	assert_float(last.grain).is_equal(own * 2.0 + flat)
	assert_float(first.grain).is_equal(own * 2.0 + flat)
