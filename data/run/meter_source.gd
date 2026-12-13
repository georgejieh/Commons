class_name MeterSource
extends Resource
## One row of the meter table: a named cause and how far it moves one meter.

## The cause's name.
@export var id: String
## The meter it moves: `RunMeters.FAMINE`, `RunMeters.DENUNCIATION`, or a villager family's own
## count (`VillagerStates.HUNGER_METER`, `VillagerStates.DENUNCIATION_METER`). Meters are named
## by these strings throughout, so there is no enum.
@export var meter: String
## Amount added to the meter; negative values lower it.
@export var amount: int
