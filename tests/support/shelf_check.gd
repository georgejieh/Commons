class_name ShelfCheck
extends RefCounted
## Checks a shop's shelf by paint: each thing and its label stand as far from their
## cubbyhole's posts' lit faces, within a pixel and POST_CLEAR at least (fix 12), and the
## state store's cards for the deck and their tags stand centred as one group between the
## last cubbyhole's posts the same way (fix 14: the group stood 4 px from one post and 11
## from the other).

## The least room between a cubbyhole's post and the thing or label beside it.
const POST_CLEAR: float = 4.0
## How far the two gaps may differ, in pixels.
const SLACK: float = 1.0


## Asserts every cubbyhole of store's shelf stands its group centred between its posts.
static func check(suite: GdUnitTestSuite, store: StoreScreen, where: String) -> void:
	var label: RoomBox = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
	var faces: Vector2 = _faces()
	for found: Node in store.shelf.row.find_children("*", "PropButton", true, false):
		var prop: PropButton = found
		if prop.rest_face() == null or not prop.is_visible_in_tree():
			continue
		var paint: Rect2 = ArtSilhouette.in_rect(prop.rest_face(), prop.thing_rect())
		var plate: Rect2 = label.painted_rect(prop.plate_rect())
		var left: float = paint.position.x - faces.x
		var right: float = prop.size.x - faces.y - plate.end.x
		_even(suite, left, right, "%s '%s'" % [where, prop.text])
	if store.market or not store.deck_goods.strip.is_visible_in_tree():
		return
	var strip: HBoxContainer = store.deck_goods.strip
	var hole: Rect2 = (strip.get_parent() as Control).get_global_rect()
	var items: Array[Node] = strip.get_children()
	var first: Control = items[0]
	var last: Control = items[items.size() - 1]
	var rack: CardRack = first.get_child(0)
	var tag: Button = last.get_child(last.get_child_count() - 1)
	var style: RoomBox = tag.get_theme_stylebox("normal")
	var from: float = (rack.get_global_transform() * rack.painted()).position.x
	var to: float = style.painted_rect(tag.get_global_rect()).end.x
	_even(suite, from - hole.position.x - faces.x, hole.end.x - faces.y - to, where + " cards")


## How far in from a cubbyhole's box its posts' lit faces stand, left and right.
static func _faces() -> Vector2:
	var cubby: RoomPart = RoomKit.part(RoomParts.CUBBY)
	var face: Vector2 = RoomKit.ROOM.post_face
	return (face - Vector2(cubby.bleed.x, cubby.bleed.z)) * cubby.drawn


static func _even(suite: GdUnitTestSuite, left: float, right: float, named: String) -> void:
	var seen: String = "%s: %.1f | %.1f from the posts" % [named, left, right]
	suite.assert_float(minf(left, right)).override_failure_message(seen).is_greater_equal(
		POST_CLEAR
	)
	suite.assert_float(left).override_failure_message(seen).is_equal_approx(right, SLACK)
