class_name LevyEffect
extends ModifierEffect
## Levy: each round, after the kitty and before the plot swap, the holder's highest cards
## go to the seat on their left, which returns the same number of its lowest. Highest and
## lowest use each seat's own rank order (CardPick).

## Parameter key: number of cards each side hands over.
const CARDS: String = "cards"
## The debuff's ID, recorded on every move it makes.
const DEBUFF_ID: String = "levy"


## Returns the parameters the effect needs: the number of cards.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CARDS])


## Trades the holder's highest cards for the lowest of the seat on its left.
func round_start(context: RoundContext) -> void:
	if context.round_state == null:
		return
	var left: int = Seats.left(holder_seat)
	var count: int = parameters[CARDS]
	var given: Array[int] = CardPick.extremes(
		context.round_state.view_for(holder_seat).own_cards,
		context.table.map_for(holder_seat),
		true,
		count
	)
	var taken: Array[int] = CardPick.extremes(
		context.round_state.view_for(left).own_cards, context.table.map_for(left), false, count
	)
	context.trade(DEBUFF_ID, holder_seat, given, left, taken)
