class_name MarkCardsEffect
extends CampaignEffect
## Campaigns that mark cards in the player's hand for the rest of the run: Registration
## Drive stamps them as the player's, the others give an enhancement that replaces any
## other. A card that already has the mark is refused.

## The enhancement ID given, or CardInstance.NO_ID for the player's stamp.
var enhancement: String = CardInstance.NO_ID


func _init(enhancement_id: String) -> void:
	enhancement = enhancement_id


## Refuses when a chosen card already has the mark.
func check(context: CampaignContext) -> Reason:
	for card: CardInstance in context.hand():
		if not context.card_ids.has(card.id()):
			continue
		var is_marked: bool = (
			card.owner_stamp() == context.player
			if enhancement == CardInstance.NO_ID
			else card.enhancement_id() == enhancement
		)
		if is_marked:
			return Reason.ALREADY_MARKED
	return Reason.OK


## Marks every chosen card for the rest of the run.
func apply(context: CampaignContext) -> void:
	context.mark_chosen(enhancement)
