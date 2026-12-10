class_name LandlordsLedgerEffect
extends ModifierEffect
## While the holder is landlord, kitty cards score their Grain twice. It fires for the
## Grain it added to each real play the holder makes, so the table names it.

## The round's deal. The kitty is read from it when a card scores, not when the deal
## hook runs, because a later deal hook may still change the kitty.
var _deal: DealResult = null
## The Grain added to the play being scored, card by card. Scoring a play runs its card
## hooks and then its play hooks, for a preview too, so the play hook closes the sum.
var _adding: float = 0.0
## The Grain added to the last play scored. The turn hook, which runs for real plays only
## and right after the play was scored, fires for it.
var _added: float = 0.0


## Remembers the round's deal, to read its kitty when a card scores.
func on_deal(context: DealContext) -> void:
	_deal = context.deal


## Takes the deal when the Cadre is handed back into the round after the deal.
func handed_back(deal: DealResult) -> void:
	_deal = deal


## Doubles the Grain of a kitty card the landlord holder plays: its own Grain is added
## again, so another hook's flat Grain on the card is not doubled, whichever runs first.
func card_scored(context: CardContext) -> void:
	if context.is_landlord and _in_kitty(context.card.id()):
		context.grain += context.own_grain
		_adding += context.own_grain


## Closes the sum of what the play's kitty cards added; changes nothing in the play.
func play_scored(_context: PlayContext) -> void:
	_added = _adding
	_adding = 0.0


## Fires for the Grain the holder's real play just gained from the kitty.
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
