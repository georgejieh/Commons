class_name FullStore
extends RefCounted
## Stages the fullest state store: every Reform in force, every Cadre and Campaign slot
## filled, rationing on, two Directives and spare coupons. Mirrors `tools/playtest_room.gd`.

const Room := preload("res://tools/playtest_room.gd")


## Stages `app`'s run as the fullest store, with `stock` on the counter if given. The caller
## shows the store afterwards.
static func stage(app: App, stock: Array[String] = []) -> void:
	var loop: RunLoop = app.controller.run_loop()
	loop.state.reforms.assign(Room.REFORMS)
	loop.state.inventory.cadres.assign(Room.CADRES)
	loop.state.inventory.consumables.assign(Room.CAMPAIGNS)
	loop.state.rationed = true
	loop.state.coupons = Room.COUPONS
	var counter_stock: Array[String] = stock
	if counter_stock.is_empty():
		counter_stock = loop.visit.shop.stock().slice(0, loop.visit.shop.slot_count())
	loop.visit.shop.stock_with(counter_stock, Room.DIRECTIVES)
	app.controller.reseal_book()


## Returns the on-screen rect of a counter's paper together with its stand or easel.
static func counter_paint(panel: CounterPanel) -> Rect2:
	var easel: bool = panel.look() != CounterPanel.Look.LEAFLET
	var margins: Vector4 = CounterPanel.EASEL if easel else CounterPanel.STAND
	var holder_rect: Rect2 = panel.get_global_rect().grow_individual(
		margins.x, margins.y, margins.z, margins.w
	)
	var holder: Texture2D = RoomKit.art(RoomParts.EASEL if easel else RoomParts.STAND)
	return panel.painted().merge(ArtSilhouette.in_rect(holder, holder_rect))
