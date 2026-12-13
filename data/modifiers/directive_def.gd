class_name DirectiveDef
extends Resource
## One Directive: bought at the state store, it raises every hand type in its family by one
## level for the rest of the run.

## The ID that registries, saves and pools use.
@export var id: String
## The hand types it raises.
@export var hand_types: Array[Pattern.Type]
## Cost at the counter, in coupons.
@export var cost: int
## Finished runs needed before it is offered; `RunUnlocks` reads it.
@export var unlock_tier: int = 0
## String key of its name.
@export var name_key: String
## String key of its rules text.
@export var text_key: String
