class_name ClothSilhouette
extends RefCounted
## Extracts a cloth's silhouette mask from its painting: flood-fills the cloth from its
## middle across pixels lighter than the surrounding ink, within a traced outline, fills
## holes (folds, stains), then grows the mask over the ink border only.

## Cache of computed masks, by painting, outline box and middle.
static var _read: Dictionary[String, Image] = {}


## Mask of the cloth in `art` inside `outline` (painting pixels) around `middle`, over the
## rectangle that holds `outline`: opaque white on the cloth. Pixels with lightness below
## `least_light` are not cloth; the mask is grown by `ink_width` pixels over the ink.
static func of(
	art: Texture2D, outline: PackedVector2Array, middle: Vector2, least_light: float, ink_width: int
) -> Image:
	var box: Rect2i = box_of(outline)
	var key: String = "%d %s %s" % [art.get_instance_id(), box, middle]
	if _read.has(key):
		return _read[key]
	var image: Image = art.get_image()
	if image.is_compressed():
		image.decompress()
	var region: Image = image.get_region(box)
	region.convert(Image.FORMAT_RGBA8)
	var light: PackedByteArray = _lighter(region, least_light)
	var inside: PackedByteArray = _rasterized(outline, box)
	for at: int in light.size():
		inside[at] &= light[at]
	var cloth: PackedByteArray = _flood(inside, box.size.x, Vector2i(middle) - box.position)
	_fill_holes(cloth, box.size)
	var silhouette: Image = _grown(cloth, light, box.size, ink_width)
	_read[key] = silhouette
	return silhouette


## The whole-pixel rectangle that holds `outline`.
static func box_of(outline: PackedVector2Array) -> Rect2i:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	return Rect2i(Vector2i(box.position.floor()), Vector2i(box.size.ceil()))


## Row-major mask of 1 for each pixel of `box` inside `outline`.
static func _rasterized(outline: PackedVector2Array, box: Rect2i) -> PackedByteArray:
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(box.size.x * box.size.y)
	for row: int in box.size.y:
		var y: float = box.position.y + row + 0.5
		var crossings: Array[float] = []
		for index: int in outline.size():
			var a: Vector2 = outline[index]
			var b: Vector2 = outline[(index + 1) % outline.size()]
			if (a.y <= y) != (b.y <= y):
				crossings.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		crossings.sort()
		for pair: int in range(0, crossings.size() - 1, 2):
			var first_column: int = clampi(
				ceili(crossings[pair] - 0.5) - box.position.x, 0, box.size.x
			)
			var last_column: int = clampi(
				floori(crossings[pair + 1] - 0.5) - box.position.x, -1, box.size.x - 1
			)
			for column: int in range(first_column, last_column + 1):
				mask[row * box.size.x + column] = 1
	return mask


## Row-major mask of 1 for each pixel of `region` lighter than `least_light`.
static func _lighter(region: Image, least_light: float) -> PackedByteArray:
	var data: PackedByteArray = region.get_data()
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(region.get_width() * region.get_height())
	var least: float = least_light * 255.0 * 1000.0
	for at: int in mask.size():
		var luma: float = 299.0 * data[at * 4] + 587.0 * data[at * 4 + 1] + 114.0 * data[at * 4 + 2]
		mask[at] = 1 if luma > least else 0
	return mask


## Row-major mask of the pixels reachable from `start` through pixels marked in `open_mask`,
## with rows `row_width` long.
static func _flood(open_mask: PackedByteArray, row_width: int, start: Vector2i) -> PackedByteArray:
	var row_count: int = int(open_mask.size() / float(row_width))
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(row_width * row_count)
	var queue: PackedInt32Array = PackedInt32Array([start.y * row_width + start.x])
	mask[queue[0]] = 1
	var head: int = 0
	while head < queue.size():
		var at: int = queue[head]
		head += 1
		var x: int = at % row_width
		for neighbour: int in [
			at - 1 if x > 0 else -1,
			at + 1 if x < row_width - 1 else -1,
			at - row_width,
			at + row_width
		]:
			if (
				neighbour >= 0
				and neighbour < row_width * row_count
				and mask[neighbour] == 0
				and open_mask[neighbour] == 1
			):
				mask[neighbour] = 1
				queue.append(neighbour)
	return mask


## Marks as cloth every pixel the box edge cannot reach without crossing the cloth.
static func _fill_holes(cloth: PackedByteArray, extent: Vector2i) -> void:
	var row_width: int = extent.x
	var count: int = extent.x * extent.y
	var outside: PackedByteArray = PackedByteArray()
	outside.resize(count)
	var queue: PackedInt32Array = PackedInt32Array()
	for at: int in count:
		var x: int = at % row_width
		var is_edge: bool = (
			x == 0 or x == row_width - 1 or at < row_width or at >= count - row_width
		)
		if is_edge and cloth[at] == 0:
			outside[at] = 1
			queue.append(at)
	var head: int = 0
	while head < queue.size():
		var at: int = queue[head]
		head += 1
		var x: int = at % row_width
		for neighbour: int in [
			at - 1 if x > 0 else -1,
			at + 1 if x < row_width - 1 else -1,
			at - row_width,
			at + row_width
		]:
			if (
				neighbour >= 0
				and neighbour < count
				and outside[neighbour] == 0
				and cloth[neighbour] == 0
			):
				outside[neighbour] = 1
				queue.append(neighbour)
	for at: int in count:
		if outside[at] == 0:
			cloth[at] = 1


## The cloth grown by `width` pixels in each direction, over ink pixels only (those `light`
## does not mark), as a white mask. Grows along rows, then columns.
static func _grown(
	cloth: PackedByteArray, light: PackedByteArray, extent: Vector2i, width: int
) -> Image:
	var across: PackedByteArray = _spread(cloth, extent.y, extent.x, 1, extent.x, width)
	var down: PackedByteArray = _spread(across, extent.x, extent.y, extent.x, 1, width)
	var data: PackedByteArray = PackedByteArray()
	data.resize(down.size() * 2)
	for at: int in down.size():
		if cloth[at] == 1 or (down[at] == 1 and light[at] == 0):
			data[at * 2] = 255
			data[at * 2 + 1] = 255
	return Image.create_from_data(extent.x, extent.y, false, Image.FORMAT_LA8, data)


## Marks every pixel within `width` of a marked one along `lines` lines of `length` pixels;
## pixels in a line are `step` apart and line starts are `start_step` apart.
static func _spread(
	marked: PackedByteArray, lines: int, length: int, step: int, start_step: int, width: int
) -> PackedByteArray:
	var mask: PackedByteArray = marked.duplicate()
	for line: int in lines:
		var start: int = line * start_step
		var last: int = -width - 1
		for at: int in length:
			if marked[start + at * step] == 1:
				last = at
			elif at - last <= width:
				mask[start + at * step] = 1
		last = length + width + 1
		for at: int in range(length - 1, -1, -1):
			if marked[start + at * step] == 1:
				last = at
			elif last - at <= width:
				mask[start + at * step] = 1
	return mask
