class_name DeckChoice
extends RefCounted
## What the deck sheet shows while the player picks one deck card: the heading, the line before
## a pick, what picking would do or why it cannot, and the confirm ticket's text. commit() acts
## through the run controller. Subclassed by DeskChoice and ExchangeChoice.


## The small line over the heading; the base class has none.
func eyebrow() -> String:
	return ""


## The heading over the deck while a card is picked.
func title() -> String:
	return ""


## The card coming into the deck, shown beside the heading, or null.
func incoming() -> CardInstance:
	return null


## The line shown before a card is picked.
func how() -> String:
	return ""


## The text on the confirm ticket, with the price where there is one.
func confirm_text() -> String:
	return ""


## Why `_card` cannot be picked, or "" when it can.
func refusal(_card: CardInstance) -> String:
	return ""


## What picking `_card` does, shown once refusal() finds nothing.
func change(_card: CardInstance) -> String:
	return ""


## Acts on the picked card; returns false when the run refused it.
func commit(_controller: RunController, _card_id: int) -> bool:
	return false
