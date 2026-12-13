class_name CardStallParams
extends Resource
## The cards a stall offers each visit: the black market's for the private plot and the state
## store's for the communal deck.

## Cards offered each visit.
@export var offers: int = 2
## Ranks the offers are drawn from, as `Ranks` values.
@export var ranks: Array[int] = []
## Coupon cost of each rank in `ranks`, in the same order.
@export var costs: Array[int] = []
## The suit of each offer, by offer, replacing the drawn one; empty keeps the draws. Set only by
## the tutorial. The draw still happens, so the random stream advances the same.
@export var suits: Array[int] = []
## Percent of offers that carry an enhancement, drawn evenly from all of them. 0 draws none and
## leaves the random stream untouched.
@export var marked_percent: int = 0
## Extra coupons a card with an enhancement costs.
@export var mark_cost: int = 0
