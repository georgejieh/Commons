class_name ReformDef
extends Resource
## One Reform: a permanent upgrade for the rest of the run, bought at the state store. Its
## behaviour is an effect script registered by ID in `ReformRegistry`; its numbers are in
## `parameters`.

## The ID that registries, saves and pools use.
@export var id: String
## Cost at the counter, in coupons.
@export var cost: int
## Finished runs needed before it is offered; `RunUnlocks` reads it.
@export var unlock_tier: int = 0
## The numbers its effect script reads, by name.
@export var parameters: Dictionary[String, int]
## String key of its name.
@export var name_key: String
## String key of its rules text.
@export var text_key: String


## Returns the values that fill the rules text: the parameters, with Zeal in hundredths written
## as a multiple.
func text_values() -> Dictionary[String, Variant]:
	return ModifierDef.text_numbers(parameters, [ModifierDef.ZEAL_PERCENT_PREFIX])
