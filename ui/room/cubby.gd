class_name Cubby
extends RefCounted
## The room a thing and its label have in a shelf's cubbyhole (ADR 0044): between its posts,
## post_clear clear of their lit faces, and cubby_inset inside its boards over and under. Spread,
## the width the control has over its least is shared either side, so the thing and its
## label stand centred between the posts by paint (fix 12: each plate ended 1 to 2 px from
## the post on its right and 3 to 9 from the one on its left).


## The room inside cubby drawn for control's box, left, top, right and bottom; spread, with
## the width the control has over its least shared either side. None with no cubbyhole.
static func boards(cubby: RoomBox, control: Control, spread: bool) -> Vector4:
	if cubby == null:
		return Vector4.ZERO
	var room: StoreRoom = RoomKit.ROOM
	var part: RoomPart = RoomKit.part(RoomParts.CUBBY)
	var over: float = 0.0
	if spread:
		over = maxf(control.size.x - control.get_combined_minimum_size().x, 0.0) / 2.0
	var made: Vector4 = room.cubby_inset
	made.x = (room.post_face.x - part.bleed.x) * part.drawn + room.post_clear + over
	made.z = (room.post_face.y - part.bleed.z) * part.drawn + room.post_clear + over
	return made
