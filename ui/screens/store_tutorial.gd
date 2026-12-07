class_name StoreTutorial
extends RefCounted
## What the arrival's slip keeps clear of in a shop (ADR 0026, ADR 0046): the sign, the
## coupon booklet and the rails with their notices; the Cadres for sale and the words hung
## in the bare places; the plot's stall and the Directives beside them; the shelf's
## cubbyholes with their plates and Deck; the door and its notice; your board with its
## Campaigns; and what is on the counter. The bare wall between the shelf and the crowd is
## free, so a slip with no room beside what it points at stands there.

## The least room the slip leaves round each thing, so it never lies against one.
const CLEAR: float = 12.0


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
