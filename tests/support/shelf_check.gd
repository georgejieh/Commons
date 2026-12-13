class_name ShelfCheck
extends RefCounted
## Checks a shop's shelf by its painted pixels: each prop and its label sit equally far from
## their cubbyhole's posts, by at least POST_CLEAR. The state store's deck cards and tags
## are checked the same way as one group centred in the last cubbyhole.

## Least gap between a cubbyhole's post and the prop or label beside it.
const POST_CLEAR: float = 4.0
## Largest allowed difference between the two gaps, in pixels.
const SLACK: float = 1.0


## Asserts every cubbyhole of `store`'s shelf has its contents centred between its posts.
static func check(suite: GdUnitTestSuite, store: StoreScreen, context: String) -> void:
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
		_even(suite, left, right, "%s '%s'" % [context, prop.text])
	if store.market or not store.deck_goods.strip.is_visible_in_tree():
		return
	var strip: HBoxContainer = store.deck_goods.strip
	var strip_parent: Rect2 = (strip.get_parent() as Control).get_global_rect()
	var items: Array[Node] = strip.get_children()
	var first: Control = items[0]
	var last: Control = items[items.size() - 1]
	var rack: CardRack = first.get_child(0)
	var tag: Button = last.get_child(last.get_child_count() - 1)
	var style: RoomBox = tag.get_theme_stylebox("normal")
	var cards_start: float = (rack.get_global_transform() * rack.painted()).position.x
	var cards_end: float = style.painted_rect(tag.get_global_rect()).end.x
	_even(
		suite,
		cards_start - strip_parent.position.x - faces.x,
		strip_parent.end.x - faces.y - cards_end,
		context + " cards"
	)


## Returns how far in from a cubbyhole's box its posts' lit faces are, left and right.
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
