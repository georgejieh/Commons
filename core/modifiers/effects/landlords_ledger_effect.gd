class_name LandlordsLedgerEffect
extends ModifierEffect
## Landlord's Ledger: while the holder is landlord, kitty cards score their Grain twice.
## It reports the Grain it added to each real play the holder makes.

# The round's deal. The kitty is read when a card scores, not at the deal hook, because a
# later deal hook may still change it.
var _deal: DealResult = null
# Grain added to the play being scored, card by card. Card hooks run before play hooks,
# also for previews, so the play hook closes the sum.
var _adding: float = 0.0
# Grain added to the last scored play. The turn hook runs only for real plays, right after
# scoring, and reports it.
var _added: float = 0.0


## Remembers the round's deal so its kitty can be read when a card scores.
func on_deal(context: DealContext) -> void:
	_deal = context.deal


## Stores the deal when the Cadre is handed back into the round after the deal.
func handed_back(deal: DealResult) -> void:
	_deal = deal


## Doubles the Grain of a kitty card the landlord holder plays by adding the card's own
## Grain again, so another hook's flat Grain is not doubled whatever the hook order.
func card_scored(context: CardContext) -> void:
	if context.is_landlord and _in_kitty(context.card.id()):
		context.grain += context.own_grain
		_adding += context.own_grain


## Closes the sum of the Grain the play's kitty cards added; does not change the play.
func play_scored(_context: PlayContext) -> void:
	_added = _adding
	_adding = 0.0


## Reports the Grain the holder's real play just gained from the kitty.
func turn_taken(context: TurnContext) -> void:
	if context.seat != holder_seat:
		return
	if not context.is_pass() and _added > 0.0:
		memo.fire(roundi(_added))
	_added = 0.0


func _in_kitty(card_id: int) -> bool:
	if _deal == null:
		return false
	for card: CardInstance in _deal.kitty:
		if card.id() == card_id:
			return true
	return false
