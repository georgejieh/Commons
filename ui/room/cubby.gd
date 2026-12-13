class_name Cubby
extends RefCounted
## Computes the space a prop and its label have inside a shelf cubbyhole, between the posts
## and inside the boards above and below.


## Inset inside `cubby` for `control`'s box as left, top, right and bottom. With `spread`,
## the control's extra width is shared equally on both sides so its content is centred
## between the posts. Zero when there is no cubby.
static func boards(cubby: RoomBox, control: Control, spread: bool) -> Vector4:
	if cubby == null:
		return Vector4.ZERO
	var room: StoreRoom = RoomKit.ROOM
	var part: RoomPart = RoomKit.part(RoomParts.CUBBY)
	var extra_width: float = 0.0
	if spread:
		extra_width = maxf(control.size.x - control.get_combined_minimum_size().x, 0.0) / 2.0
	var inset: Vector4 = room.cubby_inset
	inset.x = (room.post_face.x - part.bleed.x) * part.drawn + room.post_clear + extra_width
	inset.z = (room.post_face.y - part.bleed.z) * part.drawn + room.post_clear + extra_width
	return inset
