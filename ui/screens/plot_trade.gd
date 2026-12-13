class_name PlotTrade
extends RefCounted
## Pending state of the plot swap sheet: the pairs made so far (a hand card for a plot card, up
## to the round's swap limit) and the card picked to start the next pair. It does not change
## the run; the sheet sends the pairs as one swap on confirmation.

## Result of a press or a pair: OK, or NO_SWAPS_LEFT when the round's swaps are used up.
enum Reason { OK, NO_SWAPS_LEFT }
## The two sides a card can be picked from.
enum Source { HAND, PLOT }

## Value for no card id or no pair index.
const NONE: int = -1

## Maximum number of pairs the round allows.
var limit: int = 0
## Hand cards traded, in pair order: `hand_ids[i]` is swapped for `plot_ids[i]`.
var hand_ids: Array[int] = []
## Plot cards brought in, in pair order.
var plot_ids: Array[int] = []
## The card picked to start a pair, or NONE.
var picked: int = NONE
## Side the picked card came from; valid only while `picked` is not NONE.
var picked_side: Source = Source.HAND


func _init(swap_limit: int) -> void:
	limit = swap_limit


## Number of pairs made so far.
func pairs() -> int:
	return hand_ids.size()


## Number of pairs still allowed.
func left() -> int:
	return limit - pairs()


## Index of the pair containing `card_id`, or NONE.
func pair_of(card_id: int) -> int:
	var hand_index: int = hand_ids.find(card_id)
	return hand_index if hand_index >= 0 else plot_ids.find(card_id)


## True when `card_id` is in a pair on either side.
func is_traded(card_id: int) -> bool:
	return pair_of(card_id) != NONE


## Handles a press on `card_id` on `side`. A traded card has its pair undone; the picked
## card is unpicked; a card on the other side of the picked one makes a pair; otherwise the
## card is picked. A new pick with no swaps left is refused and changes nothing.
func press(side: Source, card_id: int) -> Reason:
	if is_traded(card_id):
		undo(pair_of(card_id))
		return Reason.OK
	if picked == card_id:
		picked = NONE
		return Reason.OK
	if picked != NONE and picked_side != side:
		var hand_id: int = card_id if side == Source.HAND else picked
		var plot_id: int = picked if side == Source.HAND else card_id
		return pair(hand_id, plot_id)
	if left() <= 0:
		return Reason.NO_SWAPS_LEFT
	picked = card_id
	picked_side = side
	return Reason.OK


## Pairs `hand_id` with `plot_id` directly. A card already in a pair leaves that pair first.
func pair(hand_id: int, plot_id: int) -> Reason:
	for card_id: int in [hand_id, plot_id]:
		if is_traded(card_id):
			undo(pair_of(card_id))
	if left() <= 0:
		return Reason.NO_SWAPS_LEFT
	hand_ids.append(hand_id)
	plot_ids.append(plot_id)
	picked = NONE
	return Reason.OK


## Removes the pair at `index`; an index out of range does nothing.
func undo(index: int) -> void:
	if index < 0 or index >= pairs():
		return
	hand_ids.remove_at(index)
	plot_ids.remove_at(index)
