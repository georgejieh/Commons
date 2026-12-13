class_name PlotUpgrades
extends RefCounted
## Plot upgrades sold at the black market: one more card of room, or one more swap each
## round. Each is bought with coupons up to a limit.

## The upgrade kind that gives the plot room for one more card.
const CAPACITY: String = "capacity"
## The upgrade kind that gives one more swap each round.
const SWAPS: String = "swaps"
## Every upgrade kind the black market sells.
const KINDS: PackedStringArray = [CAPACITY, SWAPS]


## The upgrade's price including any raise from the books.
static func price(kind: String, params: PlotUpgradeParams, state: RunState) -> int:
	return RunBooks.priced(state, params.capacity_cost if kind == CAPACITY else params.swap_cost)


## Steps of this upgrade the run already has.
static func bought(state: RunState, kind: String) -> int:
	return state.plot_capacity_bonus if kind == CAPACITY else state.swap_bonus


## Maximum steps of this upgrade a run may buy.
static func limit(kind: String, params: PlotUpgradeParams) -> int:
	return params.capacity_max if kind == CAPACITY else params.swap_max


## True when the kind is known, below its limit and affordable.
static func can_buy(state: RunState, kind: String, params: PlotUpgradeParams) -> bool:
	if not KINDS.has(kind):
		return false
	return bought(state, kind) < limit(kind, params) and state.coupons >= price(kind, params, state)


## Buys one step of an upgrade; returns false and changes nothing if it cannot be bought.
static func buy(state: RunState, kind: String, params: PlotUpgradeParams) -> bool:
	if not can_buy(state, kind, params):
		return false
	state.coupons -= price(kind, params, state)
	if kind == CAPACITY:
		state.plot_capacity_bonus += 1
	else:
		state.swap_bonus += 1
	return true
