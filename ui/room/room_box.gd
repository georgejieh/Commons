class_name RoomBox
extends StyleBox
## A painted part drawn to any size (ADR 0044), as the style of a panel or a button: its
## corners and edges at their own size, its middle stretched or repeated as RoomPart says,
## what hangs past the control outside the control's box, and its shadow behind it.

## What the part is multiplied by.
var ink: Color = Color.WHITE
## How far the thing has tipped toward the hand, from 0 to 1: its shadow lengthens.
var lift: float = 0.0
## Draws a bulldog clip over the middle of the part's top, as on a clipboard.
var clipped: bool = false

var _part: RoomPart
var _art: Texture2D
var _shade: RoomShadow.Kind


func _init(part_name: String, shade: RoomShadow.Kind, inset: Vector4 = Vector4.ZERO) -> void:
	_part = RoomKit.part(part_name)
	_art = RoomKit.art(part_name)
	_shade = shade
	content_margin_left = inset.x
	content_margin_top = inset.y
	content_margin_right = inset.z
	content_margin_bottom = inset.w


## True when this draws the part named, for tests.
func shows(part_name: String) -> bool:
	return _part == RoomKit.part(part_name)


## Where the part is drawn for a control's box, what hangs past it, as a tag's cord, counted.
func drawn_rect(rect: Rect2) -> Rect2:
	return _whole(rect, _scale(rect))


## Where the part's own painted pixels lie for a control's box, its clear margin left out.
func painted_rect(rect: Rect2) -> Rect2:
	var scale: float = _scale(rect)
	return ArtSilhouette.in_slices(_art, _whole(rect, scale), scale)


## How far in from side of the part drawn for a control's box its paint starts, the median
## along that side from from to to in the control's pixels: a torn edge as it falls beside
## what stands there, and a sign's board under its chains, which are too few to count.
func paint_in(rect: Rect2, side: Side, from: float, to: float) -> float:
	var found: PackedFloat32Array = _paint_along(rect, side, from, to)
	return 0.0 if found.is_empty() else found[floori(found.size() / 2.0)]


## How far in from side its paint starts at the deepest, from from to to along it in the
## control's pixels: a curled corner where it reaches in beside what stands there.
func paint_most(rect: Rect2, side: Side, from: float, to: float) -> float:
	var found: PackedFloat32Array = _paint_along(rect, side, from, to)
	return 0.0 if found.is_empty() else found[found.size() - 1]


## How far in from side the paint starts on each line from from to to along it, in the
## control's pixels, least first.
func _paint_along(rect: Rect2, side: Side, from: float, to: float) -> PackedFloat32Array:
	var scale: float = _scale(rect)
	var box: Rect2 = _whole(rect, scale)
	var depths: PackedFloat32Array = ArtSilhouette.edge(_art, side)
	var found: PackedFloat32Array = []
	var across: bool = side == SIDE_TOP or side == SIDE_BOTTOM
	var at: float = from + 0.5
	while at < to and not depths.is_empty():
		var line: int = clampi(floori(_source(box, scale, across, at)), 0, depths.size() - 1)
		found.append((depths[line] - _part.bleed[side]) * scale)
		at += 1.0
	found.sort()
	return found


## Where a place along the part drawn over box, at in the control's pixels, falls in the
## sprite's own pixels: across it, or down it.
func _source(box: Rect2, scale: float, across: bool, at: float) -> float:
	var axis: int = 0 if across else 1
	var low: float = _part.slice[axis]
	var high: float = _part.slice[axis + 2]
	var full: float = _art.get_size()[axis]
	var length: float = box.size[axis]
	var drawn: float = scale * minf(1.0, length / maxf((low + high) * scale, 1.0))
	var into: float = at - box.position[axis]
	if into < low * drawn:
		return into / drawn
	if into >= length - high * drawn:
		return full - (length - into) / drawn
	var middle: float = full - low - high
	if _part.tiled:
		return low + fposmod(into - low * drawn, middle * scale) / scale
	return low + (into - low * drawn) / maxf(length - (low + high) * drawn, 1.0) * middle


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	RoomShadow.draw(to_canvas_item, rect, _shade, lift)
	draw_shape(to_canvas_item, rect, ink)
	if clipped:
		var room: StoreRoom = RoomKit.ROOM
		var foot: float = rect.position.y + room.board_clip - room.clip_rise
		RailSlip.clip(to_canvas_item, Vector2(rect.get_center().x, foot), room.board_clip)


## Draws the part alone for a control's box, multiplied by tint: no shadow and no clip, as
## a glow draws its shape.
func draw_shape(to_canvas_item: RID, rect: Rect2, tint: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var scale: float = _scale(rect)
	var box: Rect2 = _whole(rect, scale)
	var slice: Vector4 = _part.slice * scale
	# A control smaller than the part's own corners squeezes them.
	var across: float = minf(1.0, box.size.x / maxf(slice.x + slice.z, 1.0))
	var down: float = minf(1.0, box.size.y / maxf(slice.y + slice.w, 1.0))
	var extent: Vector2 = _art.get_size()
	var from_x: Array[float] = [0.0, _part.slice.x, extent.x - _part.slice.z, extent.x]
	var from_y: Array[float] = [0.0, _part.slice.y, extent.y - _part.slice.w, extent.y]
	var to_x: Array[float] = [
		box.position.x, box.position.x + slice.x * across, box.end.x - slice.z * across, box.end.x
	]
	var to_y: Array[float] = [
		box.position.y, box.position.y + slice.y * down, box.end.y - slice.w * down, box.end.y
	]
	for row: int in 3:
		for column: int in 3:
			var source: Rect2 = Rect2(from_x[column], from_y[row], 0.0, 0.0)
			source.end = Vector2(from_x[column + 1], from_y[row + 1])
			var target: Rect2 = Rect2(to_x[column], to_y[row], 0.0, 0.0)
			target.end = Vector2(to_x[column + 1], to_y[row + 1])
			var tiles: Vector2 = target.size
			if _part.tiled and column == 1:
				tiles.x = source.size.x * scale
			if _part.tiled and row == 1:
				tiles.y = source.size.y * scale
			_fill(to_canvas_item, target, source, tiles, tint)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return _whole(rect, _scale(rect)).grow(RoomKit.ROOM.hang_drop.x + RoomKit.ROOM.hang_drop.y)


## Where the part is drawn for a control's box, what hangs past it counted.
func _whole(rect: Rect2, scale: float) -> Rect2:
	var bleed: Vector4 = _part.bleed * scale
	return rect.grow_individual(bleed.x, bleed.y, bleed.z, bleed.w)


func _scale(rect: Rect2) -> float:
	if not _part.by_height:
		return _part.drawn
	return rect.size.y / maxf(_art.get_height() - _part.bleed.y - _part.bleed.w, 1.0)


## Covers target with source, repeated in tiles of a size, the last of a row or a column
## cut short.
func _fill(to: RID, target: Rect2, source: Rect2, tiles: Vector2, tint: Color) -> void:
	if target.size.x <= 0.0 or target.size.y <= 0.0 or tiles.x <= 0.0 or tiles.y <= 0.0:
		return
	var y: float = target.position.y
	while y < target.end.y - 0.01:
		var tall: float = minf(tiles.y, target.end.y - y)
		var x: float = target.position.x
		while x < target.end.x - 0.01:
			var wide: float = minf(tiles.x, target.end.x - x)
			var share: Vector2 = Vector2(wide, tall) / tiles
			var cut: Rect2 = Rect2(source.position, source.size * share)
			_art.draw_rect_region(to, Rect2(x, y, wide, tall), cut, tint)
			x += wide
		y += tall
