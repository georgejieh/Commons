extends WalkBase
## Playtest frames of the store as a room, each taken once per run: the state store at rest,
## staged counters and corruption stages, the menu, the black market, and the page being left.

const REFORMS: Array[String] = [
	"supply_cooperative",
	"work_point_reform",
	"enlarged_committee",
	"grain_reserve",
	"couriers_bag",
	"unplanned_economy",
]
const CADRES: Array[String] = [
	"iron_rice_bowl", "canteen", "red_banner", "peek", "stakhanovite", "red_ink"
]
const CAMPAIGNS: Array[String] = ["grain_loan", "seizure_notice", "mutual_aid"]
const DIRECTIVES: Array[String] = ["on_combined_brigades", "on_launching_satellites"]
const COUPONS: int = 999
## Cadres on a fresh counter, with `FRESH_COUPONS` to buy from it.
const FRESH: Array[String] = ["night_school", "tractor_station", "canteen"]
const FRESH_COUPONS: int = 12
## Corruption stages at which the fresh counter is shown again.
const STAGES: Array[int] = [4, 9]
## Points of the leaving animation's clock (0 to 1) that are photographed.
const HELD: Array[float] = [0.35, 0.7, 0.95]

var _store_shot: bool = false
var _market_shot: bool = false
var _leaving_shot: bool = false


## Takes the state store's frames. The store is left as it was found.
func store() -> void:
	if _store_shot:
		return
	_store_shot = true
	tree.root.gui_release_focus()
	await _mouse_move(Vector2(4, 4), 0)
	await _shot("store_room")
	var shelf: Object = member(_current(), "shelf")
	for piece: String in ["door", "reroll", "curtain"]:
		var control: Control = member(shelf, piece)
		control.grab_focus()
		await _snap("store_room_focus_%s" % ("bell" if piece == "reroll" else piece))
	await _staged()
	await _menu_frame()


## Opens the menu over the store with Escape, photographs it and closes it with Resume.
func _menu_frame() -> void:
	if _screen_id() != ScreenId.STORE:
		_fail("THE STORE WAS NOT BACK FOR ITS MENU, ON %s" % _screen_id())
		return
	await _press_key(KEY_ESCAPE)
	if not bool(app.call("menu_is_open")):
		_misclick("Escape opened no menu in the store")
		return
	await _shot("store_menu")
	await _press_text_in(member(app, "menu"), tr("pause.resume"))
	await _frames(10)
	if bool(app.call("menu_is_open")):
		_misclick("Resume did not shut the store's menu")


## Takes the black market's frame.
func market() -> void:
	if not _market_shot:
		_market_shot = true
		await _shot("market_room")


## Presses the page's button labelled `text` and waits for `screen_id` to show. With `frames`
## true, photographs the page being left first.
func go(text: String, screen_id: String, frames: bool = false) -> void:
	var button: Button = _button_in(_current(), text)
	if button == null:
		_fail("NO BUTTON '%s'" % text)
		return
	await _press(button)
	if frames and not _leaving_shot:
		_leaving_shot = true
		await _leaving_frames()
	if not await _until(func() -> bool: return _screen_id() == screen_id):
		_fail("'%s' did not lead to %s" % [text, screen_id])
	await _frames(20)


## Takes frames of the page being left, holding its clock. Nothing plays with reduced motion.
func _leaving_frames() -> void:
	var leaving: Object = null
	for child: Node in _current().get_children():
		if child.has_method("hold"):
			leaving = child
	for index: int in HELD.size():
		if leaving != null:
			leaving.call("hold", HELD[index])
		await _snap("store_leaving_%d" % index)
	if leaving != null:
		leaving.call("finish")


## Takes frames of the store with the most a run holds, a fresh counter, two of three places
## empty (one sold), then fresh at each of `STAGES`. The state is written directly and restored
## afterwards.
func _staged() -> void:
	var loop: RunLoop = _loop()
	var snapshot: Dictionary = loop.record.to_dict()
	loop.state.reforms.assign(REFORMS)
	loop.state.inventory.cadres.assign(CADRES)
	loop.state.inventory.consumables.assign(CAMPAIGNS)
	loop.state.rationed = true
	loop.state.coupons = COUPONS
	# As many Cadres as rationing leaves, with its note in the place of the rest.
	var rationed_stock: Array[String] = loop.visit.shop.stock().slice(
		0, loop.visit.shop.slot_count()
	)
	loop.visit.shop.stock_with(rationed_stock, DIRECTIVES)
	await _show("store_room_full")
	loop.state.reforms.clear()
	loop.state.inventory.cadres.clear()
	loop.state.inventory.consumables.clear()
	loop.state.rationed = false
	loop.state.coupons = FRESH_COUPONS
	loop.visit.shop.stock_with(FRESH, DIRECTIVES)
	await _show("store_room_fresh")
	var short_stock: Array[String] = ["", FRESH[1]]
	loop.visit.shop.stock_with(short_stock, DIRECTIVES)
	await _show("store_room_short")
	loop.visit.shop.stock_with(FRESH, DIRECTIVES)
	var previous_stage: int = ArtStages.stage_override
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		await _show("store_room_stage_%d" % stage)
	ArtStages.stage_override = previous_stage
	await _restore(snapshot)


## Shows the store with the run state as currently set and photographs it as `frame`.
func _show(frame: String) -> void:
	# The state is set directly by this tool, so tell the second book.
	_controller().call("reseal_book")
	app.call("show_screen", ScreenId.STORE, true)
	await _frames(20)
	await _shot(frame)
