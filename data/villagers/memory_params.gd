class_name MemoryParams
extends Resource
## How villagers remember the player: how much each kind of event adds to a family's grudge,
## how much survives each new run, and the grudge that counts as full.

## Grudge added each time a family's villager was fed. Negative, since being fed softens it.
@export var fed_weight: float = -1.0
## Grudge added each time a family's villager was bombed.
@export var bombed_weight: float = 2.0
## Grudge added each time a family's villager was denounced.
@export var denounced_weight: float = 4.0
## Grudge added each time a family's villager was betrayed.
@export var betrayed_weight: float = 1.0
## Fraction of every count kept when a new run begins.
@export var kept_per_run: float = 0.5
## A grudge score at or above this sets a bot's memory of the player to 1.
@export var full_grudge: float = 10.0
## How much a fully warm family's cooperation rises when it is the player's teammate.
@export var loyal_cooperation: float = 0.3


## Returns the grudge that a Set summary of this kind adds to a family.
func weight(kind: SetSummary.Kind) -> float:
	match kind:
		SetSummary.Kind.FED:
			return fed_weight
		SetSummary.Kind.BOMBED:
			return bombed_weight
		SetSummary.Kind.DENOUNCED:
			return denounced_weight
	return betrayed_weight
