class_name PlotSwap
extends RefCounted
## Swaps plot cards into the player's hand for one round, one for one with hand cards,
## after the landlord takes the kitty. Plot cards enter the hand as copies with their IDs
## and marks, so the plot is never changed; the replaced hand card sits out the round.


## True when the swap is allowed: equal counts within `limit`, no repeats, hand IDs in
## the hand and plot IDs in the plot.
static func is_valid(
	hand: Array[CardInstance],
	inventory: RunInventory,
	hand_ids: Array[int],
	plot_ids: Array[int],
	limit: int
) -> bool:
	if hand_ids.size() != plot_ids.size() or hand_ids.size() > limit:
		return false
	if _has_repeat(hand_ids) or _has_repeat(plot_ids):
		return false
	var held: Dictionary[int, bool] = {}
	for card: CardInstance in hand:
		held[card.id()] = true
	for card_id: int in hand_ids:
		if not held.has(card_id):
			return false
	for card_id: int in plot_ids:
		if _plot_index(inventory, card_id) < 0 or held.has(card_id):
			return false
	return true


## Replaces the hand cards `hand_ids` with copies of the plot cards `plot_ids`. The
## replaced hand cards are dropped from the round.
static func apply(
	round_state: RoundState, seat: int, state: RunState, hand_ids: Array[int], plot_ids: Array[int]
) -> void:
	var incoming: Array[CardInstance] = []
	for card_id: int in plot_ids:
		incoming.append(state.inventory.plot[_plot_index(state.inventory, card_id)].snapshot())
	round_state.exchange(seat, hand_ids, incoming)


## Maximum plot size, including upgrades.
static func capacity(state: RunState, params: RunParams) -> int:
	return params.plot_capacity + state.plot_capacity_bonus


## Maximum swaps per round, including upgrades.
static func swaps(state: RunState, params: RunParams) -> int:
	return params.swaps_per_round + state.swap_bonus


## Adds a plot card to the plot; returns false when the plot is full. Plot cards are
## created under RunState.take_plot_id().
static func store(state: RunState, card: CardInstance, params: RunParams) -> bool:
	assert(card.origin() == CardInstance.Origin.PLOT, "Only a plot card goes into the plot")
	if state.inventory.plot.size() >= capacity(state, params):
		return false
	state.inventory.plot.append(card)
	return true


static func _plot_index(inventory: RunInventory, card_id: int) -> int:
	for index: int in inventory.plot.size():
		if inventory.plot[index].id() == card_id:
			return index
	return -1


static func _has_repeat(ids: Array[int]) -> bool:
	var seen: Dictionary[int, bool] = {}
	for card_id: int in ids:
		if seen.has(card_id):
			return true
		seen[card_id] = true
	return false
