class_name UnplannedEconomyEffect
extends ReformEffect
## Unplanned Economy: between the rounds of a Quota the deck is gathered in the order the
## last round left it and cut, not shuffled (see DeckOrder).


## Returns true: the deck is gathered and cut, not shuffled.
func gathers_deck() -> bool:
	return true
