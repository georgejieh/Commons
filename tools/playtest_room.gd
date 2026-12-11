extends WalkBase
## The playtest's frames of the store as a room (ADR 0044), each taken once a run: the
## state store at rest, its door, bell and curtain with the focus, then staged in a sandbox
## put back after the most a run holds, a fresh counter of three Cadres, a short one with a
## sold place and the fresh counter again at corruption stages 4 and 9, the menu over it,
## the black market, and the page being left by the door, its clock held at three points.
## The walk's way through the curtain and the doors goes by here too, since the page takes
## a moment to leave. Development only; tools/ never ships.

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
## What a fresh counter is staged with: three Cadres, and the coupons to buy from it.
const FRESH: Array[String] = ["night_school", "tractor_station", "canteen"]
const FRESH_COUPONS: int = 12
## The corruption stages the fresh counter is shown at again, as the art decays.
const STAGES: Array[int] = [4, 9]
## Where the leaving's clock is held for its frames: near its start, part way and nearly over.
const HELD: Array[float] = [0.35, 0.7, 0.95]

var _store_shot: bool = false
var _market_shot: bool = false
var _leaving_shot: bool = false


## The state store's frames, from the store, which is left as it was found.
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


## The menu over the store, opened with Escape as a player does, photographed and shut
## with Resume: no local run shows it, and its sheet once stood in the window's corner.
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


## The black market's frame.
func market() -> void:
	if not _market_shot:
		_market_shot = true
		await _shot("market_room")


## Presses the page's button that shows text and waits until the screen it leads to is
## served; with frames set, photographs the leaving first.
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


## The page being left, its clock held; nothing plays under reduced motion.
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


## The store with the most a run holds, then with a fresh counter, then with two places of
## three empty, one of them sold, then fresh at each of STAGES, staged through the run's
## state, which only a tool does, and put back after.
func _staged() -> void:
	var loop: RunLoop = _loop()
	var snapshot: Dictionary = loop.record.to_dict()
	loop.state.reforms.assign(REFORMS)
	loop.state.inventory.cadres.assign(CADRES)
	loop.state.inventory.consumables.assign(CAMPAIGNS)
	loop.state.rationed = true
	loop.state.coupons = COUPONS
	# As many Cadres as rationing leaves, its note hanging in the place of the rest.
	var cut: Array[String] = loop.visit.shop.stock().slice(0, loop.visit.shop.slot_count())
	loop.visit.shop.stock_with(cut, DIRECTIVES)
	await _show("store_room_full")
	loop.state.reforms.clear()
	loop.state.inventory.cadres.clear()
	loop.state.inventory.consumables.clear()
	loop.state.rationed = false
	loop.state.coupons = FRESH_COUPONS
	loop.visit.shop.stock_with(FRESH, DIRECTIVES)
	await _show("store_room_fresh")
	var short: Array[String] = ["", FRESH[1]]
	loop.visit.shop.stock_with(short, DIRECTIVES)
	await _show("store_room_short")
	loop.visit.shop.stock_with(FRESH, DIRECTIVES)
	var was: int = ArtStages.stage_override
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		await _show("store_room_stage_%d" % stage)
	ArtStages.stage_override = was
	await _restore(snapshot)


## The store as the run's state was just handed over, photographed.
func _show(frame: String) -> void:
	# Handed over by this tool for the frame, so the second book is told (ADR 0022).
	_controller().call("reseal_book")
	app.call("show_screen", ScreenId.STORE, true)
	await _frames(20)
	await _shot(frame)
