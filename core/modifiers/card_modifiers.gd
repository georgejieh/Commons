class_name CardModifiers
extends RefCounted
## The only core code allowed to change a card's enhancement, seal or stamp.


## Gives `card` the enhancement `enhancement_id`, replacing any other.
static func enhance(card: CardInstance, enhancement_id: String) -> void:
	card.set_enhancement(enhancement_id)


## Gives `card` the seal `seal_id`.
static func seal(card: CardInstance, seal_id: String) -> void:
	card.set_seal(seal_id)


## Stamps `card` for seat `player`.
static func stamp(card: CardInstance, player: int) -> void:
	card.set_owner_stamp(player)
