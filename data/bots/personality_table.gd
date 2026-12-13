class_name PersonalityTable
extends Resource
## Maps Low, Mid and High to numbers. Each array has one value per `Personality.Level`.

## Added to the card count at which a landlord counts as running away.
@export var bomb_aggression: PackedFloat32Array
## Chance of passing on a teammate's play.
@export var cooperation: PackedFloat32Array
## Win-rate points a peasant's ranked play gains per unit of room it leaves its side, by
## cooperation level.
@export var room: PackedFloat32Array
## Room weight added per point of loyalty while the player is the villager's teammate.
@export var loyalty_room: float
## Win-rate points a peasant's ranked play loses per unit of room at full spite against its
## teammate.
@export var spite_room: float
## Win-rate points a ranked play of a liked hand type gains, by liking level.
@export var liking: PackedFloat32Array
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
