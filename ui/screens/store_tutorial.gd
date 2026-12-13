class_name StoreTutorial
extends RefCounted
## Finds the areas of a shop page that the tutorial's slip must keep clear of (the sign,
## booklet, rails, Cadres, shelf, door, board and counter). The bare wall between the shelf
## and the crowd is free for the slip. Also places the tutorial's Skip button.

## Minimum margin in pixels the slip leaves around each blocked area.
const CLEAR: float = 12.0

## A rail drawn off-screen, used to measure where its painted ends lie.
static var _rail: RoomBox = null


## Rect of the tutorial's Skip plate (size `extent`) in `store`: the corner used on pages
## with no rack (RackLine.page_corner). The rail container's right margin is increased so the
## painted rails end `skip_clear` short of it; without a tutorial the rails run full width.
static func skip_corner(store: StoreScreen, extent: Vector2) -> Rect2:
	var corner: Rect2 = RackLine.page_corner(extent)
	var reach: float = -INF
	for line: Rect2 in rails(store):
		reach = maxf(reach, line.end.x)
	if is_inf(reach):
		return corner
	var place: MarginContainer = _rail_place(store)
	var margin: float = place.get_theme_constant("margin_right")
	margin += reach - (corner.position.x - RoomKit.ROOM.skip_clear)
	var new_margin: int = maxi(ceili(margin), 0)
	if new_margin != place.get_theme_constant("margin_right"):
		place.add_theme_constant_override("margin_right", new_margin)
	return corner


## Screen rects of the painted rails in the shop's head row, one per line: the Reforms'
## rail and, in the black market, the notices' rail.
static func rails(store: StoreScreen) -> Array[Rect2]:
	if _rail == null:
		_rail = RoomBox.new(RoomParts.RAIL, RoomShadow.Kind.NONE)
	var rows: Array[Control] = [store.reform_stall.strip]
	if store.market:
		rows.append(store.reform_stall.strip.get_parent().get_child(0) as Control)
	var rail_rects: Array[Rect2] = []
	for row: Control in rows:
		for line: Rect2 in ReformStrip.rail_lines(row):
			rail_rects.append(row.get_global_transform() * _rail.painted_rect(line))
	return rail_rects


## The rail container in the head row (see StoreNotes.rail_place): the strip's parent, or
## in the black market the parent of the column shared with the notices.
static func _rail_place(store: StoreScreen) -> MarginContainer:
	var above: Node = store.reform_stall.strip.get_parent()
	return (above.get_parent() if store.market else above) as MarginContainer


## Screen rects in `store` that the slip keeps clear of.
static func kept(store: StoreScreen) -> Array[Rect2]:
	var blocks: Dictionary[String, Control] = store.blocks()
	var controls: Array[Control] = []
	for block: String in ["heading", "coupons", "buttons", "door", "board", "shelf", "side"]:
		controls.append(blocks[block])
	# The rail container: the Reforms' rail, with the black market's notices above it.
	controls.append(blocks["notes"].get_parent() as Control)
	for child: Node in store.cadres.row.get_children():
		if child is EmptyPlace:
			for placed: Node in child.get_children():
				controls.append(placed as Control)
		else:
			controls.append(child as Control)
	var blocked: Array[Rect2] = [store.shelf.door.notice_on_screen().grow(CLEAR)]
	for control: Control in controls:
		if (
			control != null
			and control.is_visible_in_tree()
			and control.get_global_rect().has_area()
		):
			blocked.append(control.get_global_rect().grow(CLEAR))
	return blocked
