class_name HandicapEffect
extends ModifierEffect
## The Handicap (boss): each deal, random cards from the holder's hand are set aside face
## up for the round, more as the Years pass. Every seat sees them.

## Parameter key: cards set aside in Year 1.
const CARDS: String = "cards"
## Parameter key: Years per additional card set aside.
const YEARS_PER_CARD: String = "years_per_card"


## Returns the parameters the effect needs: initial cards and Years per extra card.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CARDS, YEARS_PER_CARD])


## Returns how many cards a deal sets aside in `year`, from `values`.
static func count_at(values: Dictionary[String, int], year: int) -> int:
	@warning_ignore("integer_division")
	return values[CARDS] + maxi(year - 1, 0) / maxi(values[YEARS_PER_CARD], 1)


## Sets aside cards drawn in card-ID order, so the draw does not depend on hand storage.
func on_deal(context: DealContext) -> void:
	var hand: Hand = context.deal.hands[holder_seat]
	var ids: Array[int] = []
	for card: CardInstance in hand.cards():
		ids.append(card.id())
	ids.sort()
	for _card: int in mini(count_at(parameters, context.year), ids.size()):
		var pick: int = context.stream.next_int(0, ids.size() - 1)
		var card: CardInstance = hand.remove(ids[pick])
		ids.remove_at(pick)
		context.deal.set_aside.append(card)
		context.deal.deck_counts[card.base_rank()] -= 1
