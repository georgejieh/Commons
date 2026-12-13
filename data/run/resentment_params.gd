class_name ResentmentParams
extends Resource
## What adds Resentment, and by how much. Resentment runs from 0 to `cap`.

## Most Resentment there can be, in points.
@export var cap: int = 100
## Added each time the player buys from the black market.
@export var private_purchase: int = 5
## Added at each Set's end for every private Cadre the player holds.
@export var private_cadre: int = 2
## Added for each scored card that carries the player's own stamp.
@export var stamped_card: int = 1
## Added when the player grabs the landlord seat from a villager who held it.
@export var grab: int = 4
## Added for each step by which a met Quota is overfulfilled: the village pays for the norm.
@export var overfulfilment: int = 1
## Denunciation added at each Set's end, sampled at Resentment as a share of `cap`. This is the
## only mapping from Resentment to Denunciation.
@export var denunciation: Curve
## How much a bot holds against the player at full Resentment, before its grudge scales it.
@export var grudge_at_max: float = 1.0
