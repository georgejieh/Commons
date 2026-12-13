class_name PlotUpgradeParams
extends Resource
## The upgrades the black market sells for the private plot: more card capacity and more swaps
## each round. The cards themselves come from `CardStallParams`.

## Coupons for one more card of plot capacity.
@export var capacity_cost: int = 6
## Most capacity upgrades a run can buy.
@export var capacity_max: int = 2
## Coupons for one more swap each round.
@export var swap_cost: int = 8
## Most swap upgrades a run can buy.
@export var swap_max: int = 1
