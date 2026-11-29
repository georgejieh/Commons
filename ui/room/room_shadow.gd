class_name RoomShadow
extends RefCounted
## The one shadow in a room (ADR 0044): the light is warm and at the top centre, so a thing
## that hangs on the wall casts a short soft shadow down it, and a thing that stands makes
## a dark line where its foot meets the wood. Drawn with two flat styles, so it costs one
## draw a thing, and darkened a little by the wear.

## How a thing is held: not at all, hung on the wall, or standing on its foot.
enum Kind { NONE, HANGS, STANDS }

## A foot's shadow: how far in from the thing's sides it starts, and how tall it is.
const FOOT: Vector2 = Vector2(5.0, 5.0)
## How much darker a shadow is at the most wear.
const WORN: float = 0.12

static var _hung: StyleBoxFlat = _soft()
static var _foot: StyleBoxFlat = _soft()


## Draws the shadow of a thing of box on the canvas item to. lift, from 0 to 1, is how far
## it has tipped toward the hand.
static func draw(to: RID, box: Rect2, kind: Kind, lift: float = 0.0) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var shade: Color = room.shadow
	shade.a = minf(shade.a + WORN * BowlGrime.wear(), 1.0)
	if kind == Kind.HANGS:
		_hung.shadow_color = shade
		_hung.shadow_size = roundi(room.hang_soft.x + room.hang_soft.y * lift)
		var drop: Vector2 = Vector2(0.0, room.hang_drop.x + room.hang_drop.y * lift)
		_hung.draw(to, Rect2(box.position + drop, box.size))
	elif kind == Kind.STANDS:
		_foot.shadow_color = shade
		_foot.shadow_size = roundi(room.stand_soft * (1.0 + lift))
		var at: Vector2 = Vector2(box.position.x + FOOT.x, box.end.y - FOOT.y)
		_foot.draw(to, Rect2(at, Vector2(maxf(box.size.x - FOOT.x * 2.0, 0.0), FOOT.y)))


## A style that is nothing but its own soft shadow.
static func _soft() -> StyleBoxFlat:
	var made: StyleBoxFlat = StyleBoxFlat.new()
	made.bg_color = Color.TRANSPARENT
	made.set_corner_radius_all(3)
	return made
