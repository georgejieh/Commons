class_name ArtSilhouette
extends RefCounted
## Where a painted thing's own pixels lie, as a box: the clear margin every sprite is cut
## with, and the shape's own (a sack's neck, a calendar's rings), left out. What stands in
## a row by its looks, as the desk's rack, is spaced and centred by these boxes, not by
## the controls', which differ from the paint by a few px from thing to thing.

## Each sprite's painted box, in its own pixels, found once.
static var _found: Dictionary[Texture2D, Rect2] = {}
## Each sprite's edges as edge() reads them, found once.
static var _edges: Dictionary[Texture2D, Array] = {}


## The box a sprite's painted pixels take, in its own pixels.
static func used(texture: Texture2D) -> Rect2:
	if not _found.has(texture):
		var image: Image = texture.get_image()
		var box: Rect2 = Rect2(Vector2.ZERO, texture.get_size())
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			# An imported picture can be stored smaller than it is drawn.
			var ratio: Vector2 = texture.get_size() / Vector2(image.get_size())
			var found: Rect2 = Rect2(image.get_used_rect())
			box = Rect2(found.position * ratio, found.size * ratio)
		_found[texture] = box
	return _found[texture]


## How far in from side a sprite's paint starts on each of its lines across that side, in
## its own pixels: the first pixel at least half opaque, so a torn edge is read as it falls.
static func edge(texture: Texture2D, side: Side) -> PackedFloat32Array:
	if not _edges.has(texture):
		var found: Array[PackedFloat32Array] = []
		var image: Image = texture.get_image()
		if image != null and image.is_compressed():
			image.decompress()
		for each: int in 4:
			found.append(ArtSilhouette._depths(image, each, texture.get_size()))
		_edges[texture] = found
	return _edges[texture][side]


## How far in from side the paint starts on each line across that side, in the pixels of a
## sprite drawn shown big, whatever size its image is stored at.
static func _depths(image: Image, side: int, shown: Vector2) -> PackedFloat32Array:
	var depths: PackedFloat32Array = []
	if image == null or image.is_empty():
		return depths
	var extent: Vector2i = image.get_size()
	var ratio: Vector2 = shown / Vector2(extent)
	var across: bool = side == SIDE_TOP or side == SIDE_BOTTOM
	var reach: int = extent.y if across else extent.x
	var far: bool = side == SIDE_RIGHT or side == SIDE_BOTTOM
	depths.resize(roundi(shown.x if across else shown.y))
	for line: int in depths.size():
		var stored: int = floori(line / (ratio.x if across else ratio.y))
		var depth: int = 0
		while depth < reach:
			var into: int = reach - 1 - depth if far else depth
			var pixel: Vector2i = Vector2i(stored, into) if across else Vector2i(into, stored)
			if image.get_pixelv(pixel).a >= 0.5:
				break
			depth += 1
		depths[line] = depth * (ratio.y if across else ratio.x)
	return depths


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
		var style: StyleBox = thing.get_theme_stylebox("panel")
		if style is RoomBox:
			return (style as RoomBox).painted_rect(whole)
		if style is StyleBoxTexture:
			return ArtSilhouette._sheet(style as StyleBoxTexture, whole)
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


## The painted box of thing on screen, as of() finds it.
static func on_screen(thing: Control) -> Rect2:
	return thing.get_global_transform() * ArtSilhouette.of(thing)


## A sheet's painted box as its style draws it over whole: its corners at their own size.
static func _sheet(style: StyleBoxTexture, whole: Rect2) -> Rect2:
	if style.texture == null:
		return whole
	var drawn: Rect2 = whole.grow_individual(
		style.expand_margin_left,
		style.expand_margin_top,
		style.expand_margin_right,
		style.expand_margin_bottom
	)
	return ArtSilhouette.in_slices(style.texture, drawn, 1.0)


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
