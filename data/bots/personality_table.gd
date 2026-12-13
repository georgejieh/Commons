class_name PersonalityTable
extends Resource
## Maps Low, Mid and High to numbers. Each array has one value per `Personality.Level`.

## Added to the card count at which a landlord counts as running away.
@export var bomb_aggression: PackedFloat32Array
## Chance of passing on a teammate's play.
@export var cooperation: PackedFloat32Array
## Chance of declaring true need.
@export var honesty: PackedFloat32Array
## Subtracted from the bid thresholds.
@export var ambition: PackedFloat32Array
## Score added, per point of memory, for answering a seat.
@export var grudge: PackedFloat32Array
## Share of true need that a lie adds, per level.
@export var lie_share: PackedFloat32Array
## Least amount a lie adds to true need, in work points.
@export var lie_floor: int
