class_name StruggleSessionEffect
extends ModifierEffect
## Boss: at each deal the holder's highest card moves to the kitty in exchange for the
## kitty's lowest card, so every card stays in play.


## Swaps the holder's highest card for the kitty's lowest.
func on_deal(context: DealContext) -> void:
	var hand: Hand = context.deal.hands[holder_seat]
	if hand.size() == 0 or context.deal.kitty.is_empty():
		return
	var highest: CardInstance = hand.cards()[0]
	for card: CardInstance in hand.cards():
		if _above(card, highest):
			highest = card
	var lowest_index: int = 0
	for index: int in context.deal.kitty.size():
		if _above(context.deal.kitty[lowest_index], context.deal.kitty[index]):
			lowest_index = index
	var kitty_card: CardInstance = context.deal.kitty[lowest_index]
	hand.remove(highest.id())
	hand.add(kitty_card)
	context.deal.kitty[lowest_index] = highest


# Compares by rank, then ID, so the choice never depends on hand order.
static func _above(card: CardInstance, other: CardInstance) -> bool:
	if card.base_rank() != other.base_rank():
		return card.base_rank() > other.base_rank()
	return card.id() > other.id()
