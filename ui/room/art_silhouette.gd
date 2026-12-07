class_name ArtSilhouette
extends RefCounted
## Where a painted thing's own pixels lie, as a box: the clear margin every sprite is cut
## with, and the shape's own (a sack's neck, a calendar's rings), left out. What stands in
## a row by its looks, as the desk's rack, is spaced and centred by these boxes, not by
## the controls', which differ from the paint by a few px from thing to thing.

## Each sprite's painted box, in its own pixels, found once.
static var _found: Dictionary[Texture2D, Rect2] = {}


## The box a sprite's painted pixels take, in its own pixels.
static func used(texture: Texture2D) -> Rect2:
	if not _found.has(texture):
		var image: Image = texture.get_image()
		var box: Rect2 = Rect2(Vector2.ZERO, texture.get_size())
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			box = Rect2(image.get_used_rect())
		_found[texture] = box
	return _found[texture]


## The painted box of a sprite drawn stretched over drawn.
static func in_rect(texture: Texture2D, drawn: Rect2) -> Rect2:
	var scale: Vector2 = drawn.size / texture.get_size()
	var box: Rect2 = used(texture)
	return Rect2(drawn.position + box.position * scale, box.size * scale)


## The painted box of a sprite drawn nine-sliced over drawn at scale: its clear margins
## lie inside its corners, which keep that scale.
static func in_slices(texture: Texture2D, drawn: Rect2, scale: float) -> Rect2:
	var box: Rect2 = used(texture)
	var far: Vector2 = (texture.get_size() - box.end) * scale
	return drawn.grow_individual(-box.position.x * scale, -box.position.y * scale, -far.x, -far.y)


## The painted box of thing in its own pixels: a panel's painted part, a picture as it is
## fitted, or for anything else the boxes of what it holds, together.
static func of(thing: Control) -> Rect2:
	var whole: Rect2 = Rect2(Vector2.ZERO, thing.size)
	if thing is PanelContainer:
		var box: RoomBox = thing.get_theme_stylebox("panel") as RoomBox
		if box != null:
			return box.painted_rect(whole)
	if thing is TextureRect and (thing as TextureRect).texture != null:
		return ArtSilhouette._picture(thing as TextureRect)
	var found: Rect2 = Rect2()
	for child: Node in thing.get_children():
		var held: Control = child as Control
		if held == null or not held.visible:
			continue
		var box: Rect2 = ArtSilhouette.of(held)
		box.position += held.position
		found = box if not found.has_area() else found.merge(box)
	return found if found.has_area() else whole


## A picture's painted box as its control fits it: kept to its shape and centred.
static func _picture(picture: TextureRect) -> Rect2:
	var texture: Texture2D = picture.texture
	var shape: Vector2 = texture.get_size()
	var drawn: Rect2 = Rect2(Vector2.ZERO, picture.size)
	if picture.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
		var scale: float = minf(picture.size.x / shape.x, picture.size.y / shape.y)
		drawn.size = shape * scale
		drawn.position = (picture.size - drawn.size) / 2.0
	return in_rect(texture, drawn)
