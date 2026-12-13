class_name RoundScript
extends RefCounted
## Builds rounds for tests.


## Deals stacked hands from text. Each seat's text takes the next unused cards of a plain
## deck; the deck's rank counts are those of the whole plain deck.
static func stacked_deal(seat_texts: Array[String], kitty_text: String) -> DealResult:
	var plain: Deck = Deck.new()
	var pool: Array[CardInstance] = plain.cards()
	var deal: DealResult = DealResult.new()
	deal.deck_counts = plain.rank_counts()
	for text: String in seat_texts:
		var hand: Hand = Hand.new()
		for card: CardInstance in _take(pool, text):
			hand.add(card)
		deal.hands.append(hand)
	deal.kitty = _take(pool, kitty_text)
	return deal


## Returns the action that plays the cards `text` names, using the seat's lowest-ID cards.
static func play(round_state: RoundState, text: String) -> RoundAction:
	var rules: RuleSet = RuleSet.default_rules()
	var map: PackedByteArray = Ranks.identity_map()
	return round_state.action_for(Classifier.classify(RankText.counts(text), rules, map).pattern)


## Classifies `cards` by their printed ranks, as a player's selection is classified.
static func classify(
	cards: Array[CardInstance], rules: RuleSet, rank_map: PackedByteArray
) -> Classification:
	return Classifier.classify(CardSelection.printed_counts(cards), rules, rank_map)


static func _take(pool: Array[CardInstance], text: String) -> Array[CardInstance]:
	var taken: Array[CardInstance] = []
	for symbol: String in text:
		var rank: int = RankText.rank(symbol)
		for index: int in pool.size():
			if pool[index].base_rank() == rank:
				taken.append(pool[index])
				pool.remove_at(index)
				break
	return taken
