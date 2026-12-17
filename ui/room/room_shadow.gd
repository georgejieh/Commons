class_name RoomShadow
extends RefCounted
## Draws the shadows in a room: a soft shadow below a prop hanging on the wall, and a dark
## line under a prop standing on its foot. Shadows darken slightly with wear.

## How a prop is held: not at all, hanging on the wall, or standing on its foot.
enum Kind { NONE, HANGS, STANDS }

## Foot shadow: inset from each side of the prop (x) and height (y), in pixels.
const FOOT: Vector2 = Vector2(5.0, 5.0)
## How much darker the shadow is at maximum wear.
const WORN: float = 0.12

static var _hung: StyleBoxFlat = _soft()
static var _foot: StyleBoxFlat = _soft()


## Draws the shadow of a prop occupying `box` on `canvas_item`. `lift`, from 0 to 1, is how
## far it has tipped toward the pointer. `strength`, from 0 to 1, thins the shadow of a prop
## held above what its shadow falls on.
static func draw(
	canvas_item: RID, box: Rect2, kind: Kind, lift: float = 0.0, strength: float = 1.0
) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var shade: Color = room.shadow
	shade.a = minf(shade.a + WORN * BowlGrime.wear(), 1.0) * strength
	if kind == Kind.HANGS:
		_hung.shadow_color = shade
		_hung.shadow_size = roundi(room.hang_soft.x + room.hang_soft.y * lift)
		var drop: Vector2 = Vector2(0.0, room.hang_drop.x + room.hang_drop.y * lift)
		_hung.draw(canvas_item, Rect2(box.position + drop, box.size))
	elif kind == Kind.STANDS:
		_foot.shadow_color = shade
		_foot.shadow_size = roundi(room.stand_soft * (1.0 + lift))
		var at: Vector2 = Vector2(box.position.x + FOOT.x, box.end.y - FOOT.y)
		_foot.draw(canvas_item, Rect2(at, Vector2(maxf(box.size.x - FOOT.x * 2.0, 0.0), FOOT.y)))


## A transparent style that draws only its soft shadow.
static func _soft() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.set_corner_radius_all(3)
	return style
