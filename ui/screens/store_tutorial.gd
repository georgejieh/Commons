class_name StoreTutorial
extends RefCounted
## What the arrival's slip keeps clear of in a shop (ADR 0026, ADR 0046): the sign, the
## coupon booklet and the rails with their notices; the Cadres for sale and the words hung
## in the bare places; the plot's stall and the Directives beside them; the shelf's
## cubbyholes with their plates and Deck; the door and its notice; your board with its
## Campaigns; and what is on the counter. The bare wall between the shelf and the crowd is
## free, so a slip with no room beside what it points at stands there. The arrival's Skip
## stands in the corner it takes on a page with no rack, and the head row's rails stop
## short of it.

## The least room the slip leaves round each thing, so it never lies against one.
const CLEAR: float = 12.0

## The rail as drawn, to find where its painted ends lie.
static var _rail: RoomBox = null


## Where the arrival's Skip, a plate as big as extent, stands in store: in the corner it
## takes on a page with no rack (RackLine.page_corner). The rail's place is cut short at
## the right so its painted rails end skip_clear left of it; with no arrival, nothing asks
## and the rails run their full width.
static func skip_corner(store: StoreScreen, extent: Vector2) -> Rect2:
	var corner: Rect2 = RackLine.page_corner(extent)
	var reach: float = -INF
	for line: Rect2 in rails(store):
		reach = maxf(reach, line.end.x)
	if is_inf(reach):
		return corner
	var place: MarginContainer = _rail_place(store)
	var cut: float = place.get_theme_constant("margin_right")
	cut += reach - (corner.position.x - RoomKit.ROOM.skip_clear)
	var want: int = maxi(ceili(cut), 0)
	if want != place.get_theme_constant("margin_right"):
		place.add_theme_constant_override("margin_right", want)
	return corner


## The painted rails of the shop's head row on screen: the Reforms' rail, and in the black
## market the rail its notices hang on, one rect per line each has laid.
static func rails(store: StoreScreen) -> Array[Rect2]:
	if _rail == null:
		_rail = RoomBox.new(RoomParts.RAIL, RoomShadow.Kind.NONE)
	var rows: Array[Control] = [store.reform_stall.strip]
	if store.market:
		rows.append(store.reform_stall.strip.get_parent().get_child(0) as Control)
	var found: Array[Rect2] = []
	for row: Control in rows:
		for line: Rect2 in ReformStrip.rail_lines(row):
			found.append(row.get_global_transform() * _rail.painted_rect(line))
	return found


## The rail's place in the head row (StoreNotes.rail_place): the strip's parent, or in the
## black market the parent of the column the notices share with it.
static func _rail_place(store: StoreScreen) -> MarginContainer:
	var above: Node = store.reform_stall.strip.get_parent()
	return (above.get_parent() if store.market else above) as MarginContainer


## Every rect on screen the slip keeps clear of in store.
static func kept(store: StoreScreen) -> Array[Rect2]:
	var blocks: Dictionary[String, Control] = store.blocks()
	var things: Array[Control] = []
	for block: String in ["heading", "coupons", "buttons", "door", "board", "shelf", "side"]:
		things.append(blocks[block])
	# The rail's place: the Reforms' rail, and over it the black market's notices.
	things.append(blocks["notes"].get_parent() as Control)
	for child: Node in store.cadres.row.get_children():
		if child is EmptyPlace:
			for hung: Node in child.get_children():
				things.append(hung as Control)
		else:
			things.append(child as Control)
	var made: Array[Rect2] = [store.shelf.door.notice_on_screen().grow(CLEAR)]
	for thing: Control in things:
		if thing != null and thing.is_visible_in_tree() and thing.get_global_rect().has_area():
			made.append(thing.get_global_rect().grow(CLEAR))
	return made
