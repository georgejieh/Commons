class_name RunParams
extends Resource
## Run numbers that later systems may replace. Meter sources live in the meter table.

## What every villager truly needs from the Commons each round, in work points.
@export var base_need: int
## Plot swaps each round, before upgrades.
@export var swaps_per_round: int
## Cards the private plot holds, before upgrades.
@export var plot_capacity: int = 4
## Most cards of one rank the communal deck may hold after the state store's exchanges. With the
## private plot's cards a hand can hold more, and every count of one rank must fit
## `CountKey.MAX_COUNT`.
@export var deck_rank_most: int = 8
## Most a meter can hold, in points.
@export var meter_max: int
## Number of Sets in a row the player may go without the landlord's seat before it costs Famine.
@export var seat_grace_sets: int
## Most steps that cost then grows to.
@export var seat_max_steps: int
