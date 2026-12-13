class_name ScoreParams
extends Resource
## Every scoring number. `hand_rate` holds `max_level` rows for each `Pattern.Type`.

## Highest level a hand type can reach.
@export var max_level: int
## Each hand type's Rate by level: the multiplier that comes from the hand type alone.
@export var hand_rate: Array[int]
## Each base rank's Grain.
@export var card_grain: Array[int]
## A Model card's Grain, in percent of its rank's.
@export var model_grain_percent: int = 200
## Grain a Sheaf card adds to its rank's.
@export var sheaf_grain: int = 10
## Zeal a scored Pennant card gives its play.
@export var pennant_zeal: float = 0.2
## Coupons a Surplus card pays the player who scores it.
@export var surplus_coupons: int = 1
## Most coupons Surplus cards pay a player in one round, counted in cards that pay.
@export var surplus_round_most: int = 2
## Least Zeal a play can score with, so a Zeal debuff never zeroes a hand.
@export var min_zeal: float = 1.0
## Multiplier on a round's score when the seat went out first.
@export var first_out_multiplier: float
## Multiplier on a won round's score when it ends in a spring.
@export var spring_multiplier: float
## Multiplier on a won round's score when it ends in an anti-spring, if the rules count one.
@export var anti_spring_multiplier: float
## Share of the round's total, in whole percent, that the losing side gives the winning side
## after the round's multipliers: rent from each peasant to a winning landlord, or the
## landlord's share seized for the peasants.
@export var loser_pays_percent: int = 33


## Returns the Rate for hand type `type` (a `Pattern.Type` value) at `level`, from 1 to
## `max_level`.
func rate_for(type: int, level: int) -> int:
	assert(level >= 1 and level <= max_level)
	return hand_rate[type * max_level + level - 1]
