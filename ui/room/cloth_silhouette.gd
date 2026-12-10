class_name ClothSilhouette
extends RefCounted
## A cloth's own silhouette, read from its painting by paint (fix 15b): the cloth flooded
## from its middle across every pixel lighter than the ink drawn round it, kept inside the
## outline traced round it, its folds and stains inside filled in, then grown over that
## ink by its width, so the silhouette is the cloth with its inked edge and no hand, sleeve
## or pole beside it. The growth takes only ink, never a pixel as light as the cloth: where
## a fist or a thumb lies against the cloth, the ink between them is thinner than the
## width, and the skin past it is as light as the cloth (fix 16). Its glow is this shape
## grown by one even margin. Read once for each painting, as the stages swap it.

## Painting, outline and middle already read, by their key.
static var _read: Dictionary[String, Image] = {}


## The silhouette of the cloth painted in art inside outline (painting pixels) round middle,
## as a mask over the box that holds outline: white, opaque on the cloth. least_light is
## the least lightness of the cloth's paint, under which a pixel is not the cloth;
## ink_width how far the silhouette is grown over the ink round it.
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
	var made: Image = _grown(cloth, light, box.size, ink_width)
	_read[key] = made
	return made


## The box that holds outline, whole pixels: where the silhouette's mask lies.
static func box_of(outline: PackedVector2Array) -> Rect2i:
	var box: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		box = box.expand(point)
	return Rect2i(Vector2i(box.position.floor()), Vector2i(box.size.ceil()))


## 1 for each pixel of box inside outline, row by row.
static func _rasterized(outline: PackedVector2Array, box: Rect2i) -> PackedByteArray:
	var made: PackedByteArray = PackedByteArray()
	made.resize(box.size.x * box.size.y)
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
			var from: int = clampi(ceili(crossings[pair] - 0.5) - box.position.x, 0, box.size.x)
			var to: int = clampi(
				floori(crossings[pair + 1] - 0.5) - box.position.x, -1, box.size.x - 1
			)
			for column: int in range(from, to + 1):
				made[row * box.size.x + column] = 1
	return made


## 1 for each pixel of region lighter than least_light, row by row.
static func _lighter(region: Image, least_light: float) -> PackedByteArray:
	var data: PackedByteArray = region.get_data()
	var made: PackedByteArray = PackedByteArray()
	made.resize(region.get_width() * region.get_height())
	var least: float = least_light * 255.0 * 1000.0
	for at: int in made.size():
		var lit: float = 299.0 * data[at * 4] + 587.0 * data[at * 4 + 1] + 114.0 * data[at * 4 + 2]
		made[at] = 1 if lit > least else 0
	return made


## 1 for each pixel reached from start across the pixels open marks, in rows wide long.
static func _flood(open: PackedByteArray, wide: int, start: Vector2i) -> PackedByteArray:
	var tall: int = int(open.size() / float(wide))
	var made: PackedByteArray = PackedByteArray()
	made.resize(wide * tall)
	var queue: PackedInt32Array = PackedInt32Array([start.y * wide + start.x])
	made[queue[0]] = 1
	var head: int = 0
	while head < queue.size():
		var at: int = queue[head]
		head += 1
		var x: int = at % wide
		for next: int in [
			at - 1 if x > 0 else -1, at + 1 if x < wide - 1 else -1, at - wide, at + wide
		]:
			if next >= 0 and next < wide * tall and made[next] == 0 and open[next] == 1:
				made[next] = 1
				queue.append(next)
	return made


## Fills what the cloth holds inside it, its darker folds and stains: every pixel the box's
## edge cannot reach without crossing the cloth.
static func _fill_holes(cloth: PackedByteArray, extent: Vector2i) -> void:
	var wide: int = extent.x
	var count: int = extent.x * extent.y
	var outside: PackedByteArray = PackedByteArray()
	outside.resize(count)
	var queue: PackedInt32Array = PackedInt32Array()
	for at: int in count:
		var x: int = at % wide
		var edge: bool = x == 0 or x == wide - 1 or at < wide or at >= count - wide
		if edge and cloth[at] == 0:
			outside[at] = 1
			queue.append(at)
	var head: int = 0
	while head < queue.size():
		var at: int = queue[head]
		head += 1
		var x: int = at % wide
		for next: int in [
			at - 1 if x > 0 else -1, at + 1 if x < wide - 1 else -1, at - wide, at + wide
		]:
			if next >= 0 and next < count and outside[next] == 0 and cloth[next] == 0:
				outside[next] = 1
				queue.append(next)
	for at: int in count:
		if outside[at] == 0:
			cloth[at] = 1


## The cloth grown by width pixels each way over its ink, the pixels light does not mark,
## as a white mask: across each row, then down each column.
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


## Marks every pixel within width of a marked one along lines: lines of length pixels, each
## step apart along its line and each line start_step from the last.
static func _spread(
	marked: PackedByteArray, lines: int, length: int, step: int, start_step: int, width: int
) -> PackedByteArray:
	var made: PackedByteArray = marked.duplicate()
	for line: int in lines:
		var start: int = line * start_step
		var last: int = -width - 1
		for at: int in length:
			if marked[start + at * step] == 1:
				last = at
			elif at - last <= width:
				made[start + at * step] = 1
		last = length + width + 1
		for at: int in range(length - 1, -1, -1):
			if marked[start + at * step] == 1:
				last = at
			elif last - at <= width:
				made[start + at * step] = 1
	return made
