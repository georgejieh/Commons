class_name CampaignDef
extends Resource
## One Campaign: a one-use item the player holds and spends at the moment its rule names. Its
## behaviour is an effect script registered by ID in `CampaignRegistry`; its numbers are in
## `parameters`.

## When a Campaign may be used.
enum When {
	## On your turn in a round.
	TURN,
	## Before the round's first play: at the opening, or on the landlord's first turn.
	OPENING,
	## On your turn in a round, or in either shop.
	TURN_OR_SHOP,
}

## The ID that registries, saves and pools use.
@export var id: String
## Whether it is collective or private.
@export var tag: ModifierDef.Tag
## Cost at the counter, in coupons.
@export var cost: int
## Finished runs needed before it is offered; `RunUnlocks` reads it.
@export var unlock_tier: int = 0
## When it may be used.
@export var when: When
## Fewest hand cards it asks for.
@export var min_cards: int = 0
## Most hand cards it asks for.
@export var max_cards: int = 0
## The numbers its effect script reads, by name.
@export var parameters: Dictionary[String, int]
## String key of its name.
@export var name_key: String
## String key of its rules text.
@export var text_key: String
## String key of the prompt line shown while it is armed.
@export var prompt_key: String


## Returns the values that fill the rules text and prompt: the parameters and the card counts.
func text_values() -> Dictionary[String, Variant]:
	var values: Dictionary[String, Variant] = ModifierDef.text_numbers(parameters, [])
	values["min_cards"] = min_cards
	values["max_cards"] = max_cards
	return values
