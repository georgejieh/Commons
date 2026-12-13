class_name RoomBox
extends StyleBox
## Style box that draws a painted room part at any size: nine-sliced with corners and edges
## at their own size and the middle stretched or tiled per RoomPart. Parts that hang past
## the control are drawn outside its rectangle, with a shadow behind.

## Colour the part is multiplied by.
var ink: Color = Color.WHITE
## How far the prop has tipped toward the pointer, from 0 to 1; lengthens the shadow.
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


## True when this draws the part named `part_name`.
func shows(part_name: String) -> bool:
	return _part == RoomKit.part(part_name)


## Rectangle the part is drawn in for a control's `rect`, including parts that hang past it.
func drawn_rect(rect: Rect2) -> Rect2:
	return _whole(rect, _scale(rect))


## Rectangle of the part's painted pixels for a control's `rect`, excluding the clear margin.
func painted_rect(rect: Rect2) -> Rect2:
	var scale: float = _scale(rect)
	return ArtSilhouette.in_slices(_art, _whole(rect, scale), scale)


## Median depth at which paint starts, in from `side`, along that side from `start` to `stop`
## in the control's pixels. The median ignores sparse features such as chains.
func paint_in(rect: Rect2, side: Side, start: float, stop: float) -> float:
	var depth_list: PackedFloat32Array = _paint_along(rect, side, start, stop)
	return 0.0 if depth_list.is_empty() else depth_list[floori(depth_list.size() / 2.0)]


## Greatest depth at which paint starts, in from `side`, along that side from `start` to
## `stop` in the control's pixels; picks up a curled corner.
func paint_most(rect: Rect2, side: Side, start: float, stop: float) -> float:
	var depth_list: PackedFloat32Array = _paint_along(rect, side, start, stop)
	return 0.0 if depth_list.is_empty() else depth_list[depth_list.size() - 1]


## Depth at which paint starts on each line from `start` to `stop` along `side`, in the
## control's pixels, sorted ascending.
func _paint_along(rect: Rect2, side: Side, start: float, stop: float) -> PackedFloat32Array:
	var scale: float = _scale(rect)
	var box: Rect2 = _whole(rect, scale)
	var depths: PackedFloat32Array = ArtSilhouette.edge(_art, side)
	var depth_list: PackedFloat32Array = []
	var is_horizontal: bool = side == SIDE_TOP or side == SIDE_BOTTOM
	var at: float = start + 0.5
	while at < stop and not depths.is_empty():
		var line: int = clampi(floori(_source(box, scale, is_horizontal, at)), 0, depths.size() - 1)
		depth_list.append((depths[line] - _part.bleed[side]) * scale)
		at += 1.0
	depth_list.sort()
	return depth_list


## Converts position `at` (control pixels) along the part drawn over `box` to a position in
## the sprite's pixels, along x when `is_horizontal`, else y.
func _source(box: Rect2, scale: float, is_horizontal: bool, at: float) -> float:
	var axis: int = 0 if is_horizontal else 1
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


## Draws the part alone in `rect`, multiplied by `tint`, without shadow or clip; used for glows.
func draw_shape(to_canvas_item: RID, rect: Rect2, tint: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var scale: float = _scale(rect)
	var box: Rect2 = _whole(rect, scale)
	var slice: Vector4 = _part.slice * scale
	# A control smaller than the part's corners squeezes them.
	var squeeze_x: float = minf(1.0, box.size.x / maxf(slice.x + slice.z, 1.0))
	var squeeze_y: float = minf(1.0, box.size.y / maxf(slice.y + slice.w, 1.0))
	var extent: Vector2 = _art.get_size()
	var from_x: Array[float] = [0.0, _part.slice.x, extent.x - _part.slice.z, extent.x]
	var from_y: Array[float] = [0.0, _part.slice.y, extent.y - _part.slice.w, extent.y]
	var to_x: Array[float] = [
		box.position.x,
		box.position.x + slice.x * squeeze_x,
		box.end.x - slice.z * squeeze_x,
		box.end.x
	]
	var to_y: Array[float] = [
		box.position.y,
		box.position.y + slice.y * squeeze_y,
		box.end.y - slice.w * squeeze_y,
		box.end.y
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


## Rectangle the part is drawn in for `rect`, including parts that hang past it.
func _whole(rect: Rect2, scale: float) -> Rect2:
	var bleed: Vector4 = _part.bleed * scale
	return rect.grow_individual(bleed.x, bleed.y, bleed.z, bleed.w)


func _scale(rect: Rect2) -> float:
	if not _part.by_height:
		return _part.drawn
	return rect.size.y / maxf(_art.get_height() - _part.bleed.y - _part.bleed.w, 1.0)


## Fills `target` with `source` repeated in tiles of size `tiles`; the last tile of a row or
## column is cut short.
func _fill(canvas_item: RID, target: Rect2, source: Rect2, tiles: Vector2, tint: Color) -> void:
	if target.size.x <= 0.0 or target.size.y <= 0.0 or tiles.x <= 0.0 or tiles.y <= 0.0:
		return
	var y: float = target.position.y
	while y < target.end.y - 0.01:
		var tile_height: float = minf(tiles.y, target.end.y - y)
		var x: float = target.position.x
		while x < target.end.x - 0.01:
			var tile_width: float = minf(tiles.x, target.end.x - x)
			var share: Vector2 = Vector2(tile_width, tile_height) / tiles
			var cut: Rect2 = Rect2(source.position, source.size * share)
			_art.draw_rect_region(canvas_item, Rect2(x, y, tile_width, tile_height), cut, tint)
			x += tile_width
		y += tile_height
