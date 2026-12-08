class_name FullStore
extends RefCounted
## Stages the state store as the walk's fullest frame does (tools/playtest_room.gd,
## store_room_full): every Reform in force, so every Cadre and Campaign slot the game
## allows, each one filled, rationing's note on the counter, two Directives and coupons to
## spare.

const Room := preload("res://tools/playtest_room.gd")


## Stages app's run as the fullest frame is staged, with stock on the counter if given;
## show the store after.
static func stage(app: App, stock: Array[String] = []) -> void:
	var loop: RunLoop = app.controller.run_loop()
	loop.state.reforms.assign(Room.REFORMS)
	loop.state.inventory.cadres.assign(Room.CADRES)
	loop.state.inventory.consumables.assign(Room.CAMPAIGNS)
	loop.state.rationed = true
	loop.state.coupons = Room.COUPONS
	var cut: Array[String] = stock
	if cut.is_empty():
		cut = loop.visit.shop.stock().slice(0, loop.visit.shop.slot_count())
	loop.visit.shop.stock_with(cut, Room.DIRECTIVES)
	app.controller.reseal_book()


## The paint of a counter's paper and what holds it, its stand or easel, on screen.
static func counter_paint(panel: CounterPanel) -> Rect2:
	var easel: bool = panel.look() != CounterPanel.Look.LEAFLET
	var past: Vector4 = CounterPanel.EASEL if easel else CounterPanel.STAND
	var held: Rect2 = panel.get_global_rect().grow_individual(past.x, past.y, past.z, past.w)
	var holder: Texture2D = RoomKit.art(RoomParts.EASEL if easel else RoomParts.STAND)
	return panel.painted().merge(ArtSilhouette.in_rect(holder, held))
