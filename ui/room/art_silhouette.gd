class_name ArtSilhouette
extends RefCounted
## Finds the rectangle of a sprite's painted (non-transparent) pixels, excluding its clear
## margin, so rows of props can be spaced and centred by their paint rather than their
## controls.

## Cache of each sprite's painted rectangle, in the sprite's pixels, by _key().
static var _found: Dictionary[Variant, Rect2] = {}
## Cache of each sprite's edge depths, as returned by edge(), by _key().
static var _edges: Dictionary[Variant, Array] = {}


## The rectangle of `texture`'s painted pixels, in its own pixels.
static func used(texture: Texture2D) -> Rect2:
	var key: Variant = ArtSilhouette._key(texture)
	if not _found.has(key):
		var image: Image = texture.get_image()
		var box: Rect2 = Rect2(Vector2.ZERO, texture.get_size())
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			# An imported picture can be stored smaller than it is drawn.
			var ratio: Vector2 = texture.get_size() / Vector2(image.get_size())
			var found: Rect2 = Rect2(image.get_used_rect())
			box = Rect2(found.position * ratio, found.size * ratio)
		_found[key] = box
	return _found[key]


## For each line across `side`, how far in from that side the paint starts, in the sprite's
## pixels. Paint starts at the first pixel at least half opaque.
static func edge(texture: Texture2D, side: Side) -> PackedFloat32Array:
	var key: Variant = ArtSilhouette._key(texture)
	if not _edges.has(key):
		var depths_by_side: Array[PackedFloat32Array] = []
		var image: Image = texture.get_image()
		if image != null and image.is_compressed():
			image.decompress()
		for each_side: int in 4:
			depths_by_side.append(ArtSilhouette._depths(image, each_side, texture.get_size()))
		_edges[key] = depths_by_side
	return _edges[key][side]


## What a sprite's measurements are cached under: its file, so the cache does not keep the
## sprite loaded after its page closes, or the sprite itself when it has no file.
static func _key(texture: Texture2D) -> Variant:
	if texture.resource_path.is_empty():
		return texture
	return texture.resource_path


## Like edge(), measured in the pixels of the sprite drawn at `drawn_size`, whatever size the
## image is stored at.
static func _depths(image: Image, side: int, drawn_size: Vector2) -> PackedFloat32Array:
	var depths: PackedFloat32Array = []
	if image == null or image.is_empty():
		return depths
	var extent: Vector2i = image.get_size()
	var ratio: Vector2 = drawn_size / Vector2(extent)
	var is_horizontal: bool = side == SIDE_TOP or side == SIDE_BOTTOM
	var reach: int = extent.y if is_horizontal else extent.x
	var is_far_side: bool = side == SIDE_RIGHT or side == SIDE_BOTTOM
	depths.resize(roundi(drawn_size.x if is_horizontal else drawn_size.y))
	for line: int in depths.size():
		var stored: int = floori(line / (ratio.x if is_horizontal else ratio.y))
		var depth: int = 0
		while depth < reach:
			var into: int = reach - 1 - depth if is_far_side else depth
			var pixel: Vector2i = (
				Vector2i(stored, into) if is_horizontal else Vector2i(into, stored)
			)
			if image.get_pixelv(pixel).a >= 0.5:
				break
			depth += 1
		depths[line] = depth * (ratio.y if is_horizontal else ratio.x)
	return depths


## The painted rectangle of a sprite stretched over `drawn`.
static func in_rect(texture: Texture2D, drawn: Rect2) -> Rect2:
	var scale: Vector2 = drawn.size / texture.get_size()
	var box: Rect2 = used(texture)
	return Rect2(drawn.position + box.position * scale, box.size * scale)


## The painted rectangle of a nine-sliced sprite drawn over `drawn` with corners at `scale`.
static func in_slices(texture: Texture2D, drawn: Rect2, scale: float) -> Rect2:
	var box: Rect2 = used(texture)
	var far: Vector2 = (texture.get_size() - box.end) * scale
	return drawn.grow_individual(-box.position.x * scale, -box.position.y * scale, -far.x, -far.y)


## The painted rectangle of `control` in its own pixels: a panel's painted part, a picture as
## fitted, or otherwise the union of its visible children's rectangles.
static func of(control: Control) -> Rect2:
	var whole: Rect2 = Rect2(Vector2.ZERO, control.size)
	if control is PanelContainer:
		var style: StyleBox = control.get_theme_stylebox("panel")
		if style is RoomBox:
			return (style as RoomBox).painted_rect(whole)
		if style is StyleBoxTexture:
			return ArtSilhouette._sheet(style as StyleBoxTexture, whole)
	if control is TextureRect and (control as TextureRect).texture != null:
		return ArtSilhouette._picture(control as TextureRect)
	var merged: Rect2 = Rect2()
	for child: Node in control.get_children():
		var child_control: Control = child as Control
		if child_control == null or not child_control.visible:
			continue
		var box: Rect2 = ArtSilhouette.of(child_control)
		box.position += child_control.position
		merged = box if not merged.has_area() else merged.merge(box)
	return merged if merged.has_area() else whole


## The painted rectangle of `control` in screen coordinates.
static func on_screen(control: Control) -> Rect2:
	return control.get_global_transform() * ArtSilhouette.of(control)


## A sheet's painted rectangle over `whole`, with its corners at their own size.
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


## A picture's painted rectangle after the control fits it, keeping its aspect and centring.
static func _picture(picture: TextureRect) -> Rect2:
	var texture: Texture2D = picture.texture
	var shape: Vector2 = texture.get_size()
	var drawn: Rect2 = Rect2(Vector2.ZERO, picture.size)
	if picture.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
		var scale: float = minf(picture.size.x / shape.x, picture.size.y / shape.y)
		drawn.size = shape * scale
		drawn.position = (picture.size - drawn.size) / 2.0
	return in_rect(texture, drawn)
