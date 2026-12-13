class_name Dealer
extends RefCounted
## Shuffles on the deal stream and deals. A bias is applied as bounded swaps after the
## shuffle, so a deal is O(n) with no rejection sampling. Only one bias applies per deal.

## Number of seats dealt to.
const SEATS: int = Seats.COUNT
## Cards dealt to each seat.
const HAND_SIZE: int = 17
## Cards left over for the kitty.
const KITTY_SIZE: int = 3


## Shuffles the cards on `stream`, applies `bias` if any, and deals. The cards must number
## three hands and a kitty.
static func deal(
	cards: Array[CardInstance], stream: RandomStream, bias: DealBias = null
) -> DealResult:
	return deal_in_order(arrange(cards, stream, bias))


## Deals `order` without shuffling: seat 0's hand first, then seat 1's, seat 2's and the
## kitty.
static func deal_in_order(order: Array[CardInstance]) -> DealResult:
	assert(order.size() == SEATS * HAND_SIZE + KITTY_SIZE)
	var result: DealResult = DealResult.new()
	for seat: int in SEATS:
		var hand: Hand = Hand.new()
		for offset: int in HAND_SIZE:
			hand.add(order[seat * HAND_SIZE + offset])
		result.hands.append(hand)
	result.kitty = order.slice(SEATS * HAND_SIZE)
	result.deck_counts.resize(Ranks.COUNT)
	for card: CardInstance in order:
		result.deck_counts[card.base_rank()] += 1
	return result


## Returns the cards in deal order: seat 0's hand, seat 1's, seat 2's, then the kitty.
static func arrange(
	cards: Array[CardInstance], stream: RandomStream, bias: DealBias = null
) -> Array[CardInstance]:
	assert(cards.size() == SEATS * HAND_SIZE + KITTY_SIZE)
	var order: Array[CardInstance] = cards.duplicate()
	_fisher_yates(order, stream)
	if bias != null and bias.multiplier > 1.0:
		_apply_bias(order, bias, stream)
	return order


## Applies `bias` to a finished deal in place, as arrange() would. Lets the deal hook run
## the bias with every other deal effect.
static func rebias(dealt: DealResult, bias: DealBias, stream: RandomStream) -> void:
	if bias == null or bias.multiplier <= 1.0:
		return
	var order: Array[CardInstance] = []
	for hand: Hand in dealt.hands:
		order.append_array(hand.cards())
	order.append_array(dealt.kitty)
	_apply_bias(order, bias, stream)
	for seat: int in dealt.hands.size():
		var hand: Hand = Hand.new()
		for offset: int in HAND_SIZE:
			hand.add(order[seat * HAND_SIZE + offset])
		dealt.hands[seat] = hand
	dealt.kitty = order.slice(dealt.hands.size() * HAND_SIZE)


static func _fisher_yates(order: Array[CardInstance], stream: RandomStream) -> void:
	for index: int in range(order.size() - 1, 0, -1):
		_swap(order, index, stream.next_int(0, index))


# Swaps each outside copy of the rank into the seat with the chance that lifts its total
# odds from q to multiplier × q: q + (1 − q) × p = multiplier × q.
static func _apply_bias(order: Array[CardInstance], bias: DealBias, stream: RandomStream) -> void:
	var first: int = bias.seat * HAND_SIZE
	var chance: float = float(HAND_SIZE) / order.size()
	var swap_chance: float = (bias.multiplier - 1.0) * chance / (1.0 - chance)

	var exchangeable: PackedInt32Array = []
	for index: int in range(first, first + HAND_SIZE):
		if order[index].base_rank() != bias.rank:
			exchangeable.append(index)

	for index: int in order.size():
		if exchangeable.is_empty():
			return
		var in_seat: bool = index >= first and index < first + HAND_SIZE
		if in_seat or order[index].base_rank() != bias.rank:
			continue
		if stream.next_float() < swap_chance:
			var pick: int = stream.next_int(0, exchangeable.size() - 1)
			_swap(order, index, exchangeable[pick])
			exchangeable[pick] = exchangeable[-1]
			exchangeable.resize(exchangeable.size() - 1)


static func _swap(order: Array[CardInstance], first: int, second: int) -> void:
	var temp: CardInstance = order[first]
	order[first] = order[second]
	order[second] = temp
