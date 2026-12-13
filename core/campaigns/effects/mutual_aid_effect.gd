class_name MutualAidEffect
extends CampaignEffect
## Mutual Aid: as a peasant before the first play, the player's chosen cards go to the
## teammate, whose bot gives back the same number, chosen without seeing the player's.


## Refuses for the landlord, who has no teammate.
func check(context: CampaignContext) -> Reason:
	if context.round_state.landlord() == context.player:
		return Reason.NOT_PEASANT
	return Reason.OK


## Trades the chosen cards for the same number from the teammate's bot.
func apply(context: CampaignContext) -> void:
	var teammate_seat: int = Seats.teammate(context.player, context.round_state.landlord())
	var gift_ids: Array[int] = Bot.choose_gift(
		context.round_state.view_for(teammate_seat),
		context.seat_table(teammate_seat),
		context.card_ids.size()
	)
	context.trade(teammate_seat, context.card_ids, gift_ids)
