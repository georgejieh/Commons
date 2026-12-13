extends WalkBase
## Playtest frames in the black market, taken once per run: a Parcel bought in a sandbox that is
## restored afterwards, then the rank picker over the counter and the notice board with Cadres
## that show counts.

var _parcel_shot: bool = false
var _market_shot: bool = false


## Takes the black market's Parcel frames: the offer, then a Parcel holding a private Campaign,
## a stamped court card and a Model card, written into the run's state directly, and the stamped
## card kept. The run is restored afterwards.
func parcel() -> void:
	if _parcel_shot:
		return
	var screen: Node = _current()
	var stall: Object = member(screen, "envelope_stall")
	if stall == null or stall.call("panel", 0) == null:
		return
	_parcel_shot = true
	var loop: RunLoop = _loop()
	var snapshot: Dictionary = loop.record.to_dict()
	loop.state.coupons += 12
	loop.state.inventory.plot.clear()
	# The coupons are set directly for this frame, so tell the second book.
	_controller().call("reseal_book")
	invoke(screen, "refresh")
	await _frames(10)
	var offer: Control = stall.call("panel", 0)
	await _hover(offer)
	await _shot("market_parcel_offer")
	await _press(offer.get("buy"))
	await _settled(stall.call("overlay"))
	var parcel_items: Array[EnvelopeItem] = [
		EnvelopeItem.new(EnvelopeDef.Content.CAMPAIGN, "registration_drive"),
		EnvelopeItem.new(EnvelopeDef.Content.STAMPED_CARD, "", Ranks.KING, 1),
		EnvelopeItem.new(EnvelopeDef.Content.MODEL_CARD, "", Ranks.SEVEN, 3),
	]
	assign(loop.visit.market.envelopes, "_items", parcel_items)
	var old_overlay: Node = stall.call("overlay")
	old_overlay.queue_free()
	assign(stall, "_overlay", null)
	stall.call("resume")
	await _frames(10)
	await _shot("parcel_choices")
	var overlay: Object = stall.call("overlay")
	var papers: Array = overlay.call("papers")
	var stamped_paper: Object = papers[1]
	await _press(stamped_paper.get("keep"))
	await tree.create_timer(0.25).timeout
	await _snap("parcel_kept")
	await tree.create_timer(2.6).timeout
	await _restore(snapshot)


## Takes the rank picker frames over the counter, then the notice board with Cadres that show
## counts, one of them firing. Stock, Cadres and counts are written into the run's state
## directly and restored afterwards, so the run's record still replays.
func counter() -> void:
	if _market_shot:
		return
	_market_shot = true
	var screen: Node = _current()
	var controller: Object = _controller()
	var state: RunState = _loop().state
	var market: Object = _loop().visit.market
	var held: Array[String] = state.inventory.cadres.duplicate()
	var memos: Dictionary = state.cadre_memos.to_dict()
	var stock: Array[String] = member(market, "_stock")
	var coupons: int = state.coupons
	# One Cadre with art between two without, each showing its full rules.
	assign(market, "_stock", ["rehabilitation", "hidden_reserves", "last_sheaf"] as Array[String])
	state.coupons = maxi(coupons, 40)
	# The coupons are restored before any command; tell the second book.
	controller.call("reseal_book")
	invoke(screen, "refresh")
	await _frames(10)
	await _shot("black_market_cadre_rules")
	var counter_row: Node = member(member(screen, "cadres"), "row")
	await _press_in(counter_row.get_child(0))
	await _picker_frames(member(member(screen, "cadres"), "picker"))
	_hand_counted_cadres(state)
	invoke(screen, "refresh")
	await _shot("notice_board_counts")
	var board: Object = member(screen, "board")
	board.call("fired", controller, "seed_grain", 3)
	await _snap("notice_board_fired")
	state.inventory.cadres.assign(held)
	state.cadre_memos = CadreMemos.from_dict(memos)
	state.coupons = coupons
	controller.call("reseal_book")
	assign(market, "_stock", stock)
	invoke(screen, "refresh")
	await _frames(10)


## Takes frames of the rank picker, with a ticket focused, then cancels it.
func _picker_frames(picker: Object) -> void:
	var chips: Array = picker.call("chips")
	await _shot("black_market_rank_picker")
	if chips.size() > Ranks.SEVEN:
		var seven_chip: Control = chips[Ranks.SEVEN]
		seven_chip.grab_focus()
		await _snap("black_market_rank_focus")
	await _press(member(picker, "cancel_button"))


## Gives the player Cadres that show counts on the notice board, each with a count.
func _hand_counted_cadres(state: RunState) -> void:
	state.inventory.cadres.assign(
		["rehabilitation", "ration_coupon", "seed_grain", "steel_target", "stakhanovite"]
	)
	state.cadre_memos.entry("rehabilitation").put(CadreMemo.RANK, Ranks.SEVEN)
	state.cadre_memos.entry("ration_coupon").put(RationCouponEffect.EARNED, 2)
	state.cadre_memos.entry("seed_grain").put(SeedGrainEffect.MET, 3)
	state.cadre_memos.entry("steel_target").put(SteelTargetEffect.BOMBS, 2)
	state.cadre_memos.entry("stakhanovite").put(StakhanoviteEffect.LONG_STRAIGHTS, 1)
