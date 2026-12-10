extends WalkBase
## The landlord's kitty cards in the hand with the ledger's slip tucked behind each
## (KittySlip), forced for a frame since the walk may sit as a peasant: the round's own
## kitty when the player holds the seat, else three cards spread along the fan; then one of
## them hovered, so its words show; then that one picked, raised with its slip. The walk's
## second pass takes the same frames at the largest text size. The hand is set back as the
## run has it after.
## Development only; tools/ never ships.

## The places along the fan of the cards marked when the round gives none: early, middle
## and last.
const SPREAD: Array[float] = [0.15, 0.5, 1.0]
## Where on a fanned card the pointer rests to show its words, in its own pixels: on the
## strip the next card leaves showing.
const SPOT: Vector2 = Vector2(14.0, 84.0)


## The hand with three marked cards, then one hovered, then it picked, then the hand as it
## was.
func frames(table: Node) -> void:
	var hand: Object = member(table, "hand_view")
	var real: Array[int] = []
	real.assign(member(hand, "kitty_ids"))
	var views: Array = hand.call("views")
	if views.is_empty():
		_fail("NO HAND TO MARK")
		return
	var marking: Array[int] = real.duplicate()
	if marking.is_empty():
		for share: float in SPREAD:
			var spread: Control = views[roundi(share * (views.size() - 1))]
			marking.append(int(spread.get("card_id")))
	hand.call("mark_kitty", marking)
	await _frames(10)
	await _shot("table_kitty_hand")
	var marked: Control = null
	for card_view: Control in views:
		if bool(card_view.call("shows_kitty")):
			marked = card_view
			break
	_expect(marked != null, "NO CARD IN THE HAND SHOWS THE KITTY'S SLIP")
	if marked != null:
		await _mouse_move(marked.get_global_transform_with_canvas() * SPOT, 0)
		await _frames(90)
		await _shot("table_kitty_tip")
		await _mouse_move(Vector2(60, 1040), 0)
		await _picked_frame(marked)
	await _mouse_move(Vector2(60, 1040), 0)
	hand.call("mark_kitty", real)
	await _frames(4)


## The marked card picked, raised with its slip behind it, then put down again.
func _picked_frame(marked: Control) -> void:
	var model: Object = app.get("hand")
	var id: int = int(marked.get("card_id"))
	model.call("select_only", [id] as Array[int])
	await _frames(40)
	_expect(bool(marked.call("shows_kitty")), "THE PICKED KITTY CARD LOST ITS SLIP")
	await _shot("table_kitty_picked")
	model.call("clear")
	await _frames(20)
