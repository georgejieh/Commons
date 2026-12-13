class_name SeizureNoticeEffect
extends CampaignEffect
## Seizure Notice: takes the highest card from the opponent holding the most cards and gives
## them the player's lowest. Highest and lowest use each seat's own rank order; ties go to
## the higher card ID for the taken card and the lower for the given card. A seat with one
## card is never traded with.

## Parameter key: Resentment the notice costs.
const RESENTMENT: String = "resentment"


## Returns the parameters the effect needs: the Resentment cost.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RESENTMENT])


## Refuses when the player's hand or the target's has only one card.
func check(context: CampaignContext) -> Reason:
	var sizes: PackedInt32Array = context.round_state.remaining()
	if sizes[context.player] < 2 or sizes[target(context)] < 2:
		return Reason.HAND_TOO_SMALL
	return Reason.OK


## Trades the target's highest card for the player's lowest and adds the Resentment.
func apply(context: CampaignContext) -> void:
	var seat: int = target(context)
	var taken: int = _extreme(context, seat, true)
	var given: int = _extreme(context, context.player, false)
	context.trade(seat, [given], [taken])
	context.resent(parameters[RESENTMENT])


## Returns the opponent with the most cards; on a tie, the first in turn order after the player.
static func target(context: CampaignContext) -> int:
	var landlord: int = context.round_state.landlord()
	if landlord != context.player:
		return landlord
	var sizes: PackedInt32Array = context.round_state.remaining()
	var best: int = Seats.NONE
	var seat: int = Seats.next(context.player)
	while seat != context.player:
		if best == Seats.NONE or sizes[seat] > sizes[best]:
			best = seat
		seat = Seats.next(seat)
	return best


static func _extreme(context: CampaignContext, seat: int, highest: bool) -> int:
	var rank_map: PackedByteArray = context.seat_table(seat).rank_map
	var cards: Array[CardInstance] = context.round_state.view_for(seat).own_cards
	return CardPick.extremes(cards, rank_map, highest, 1)[0]
