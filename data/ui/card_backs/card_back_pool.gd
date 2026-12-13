class_name CardBackPool
extends Resource
## Every card back design, in the order Settings shows them. The first is the default, and the
## fallback when a choice is invalid.

## Every card back.
@export var backs: Array[CardBackDef] = []


## Returns the design with this ID, or null.
func back(back_id: String) -> CardBackDef:
	for definition: CardBackDef in backs:
		if definition.id == back_id:
			return definition
	return null
