class_name TicketStock
extends RefCounted
## Builds the card stock for ticket buttons: the sheet paper scaled down, with its corners
## rounded to the plate radius (UiStyle.plate_radius) and the printed rule border following
## the curve. The corners lie inside the stylebox's unstretched margin, so every button
## shows them at this size.

## First column (and row) of the printed rule, in scaled-stock pixels.
const RULE_FROM: int = 4
## Column (and row) just past the printed rule, in scaled-stock pixels.
const RULE_TO: int = 7
## Distance in from a side at which the paper outside the rule is sampled, in pixels.
const MARGIN_AT: int = 2
## Distance in from a side at which the paper inside the rule is sampled, in pixels.
const INNER_AT: int = 9
## Number of pixels along a side that each paper and ink sample averages.
const SAMPLE_RUN: int = 20


## `paper` scaled by `scale`, with its corners cut round at `radius` pixels.
static func cut(paper: Texture2D, scale: float, radius: float) -> ImageTexture:
	var image: Image = paper.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var scaled_size: Vector2i = Vector2i(Vector2(image.get_size()) * scale)
	image.resize(scaled_size.x, scaled_size.y, Image.INTERPOLATE_LANCZOS)
	var inks: Array[Color] = _inks(image)
	for y: int in scaled_size.y:
		for x: int in scaled_size.x:
			var near: Vector2 = Vector2(
				mini(x, scaled_size.x - 1 - x), mini(y, scaled_size.y - 1 - y)
			)
			if near.x < RULE_TO + radius and near.y < RULE_TO + radius:
				image.set_pixelv(Vector2i(x, y), _corner(image.get_pixel(x, y), near, radius, inks))
	return ImageTexture.create_from_image(image)


## Samples the rule's ink, the paper outside it and the paper inside it, down the middle of
## the left side.
static func _inks(image: Image) -> Array[Color]:
	var samples: Array[Color] = []
	var first_row: int = floori((image.get_height() - SAMPLE_RUN) / 2.0)
	for column: int in [floori((RULE_FROM + RULE_TO) / 2.0), MARGIN_AT, INNER_AT]:
		var total: Color = Color(0, 0, 0, 0)
		for step: int in SAMPLE_RUN:
			total += image.get_pixel(column, first_row + step)
		samples.append(total / float(SAMPLE_RUN))
	return samples


## Returns the colour of one corner pixel, where `near` is its distance from the corner on
## each axis and `original` its uncut colour. Pixels outside the round corner fade out, and
## the rule's square turn becomes an arc of half the corner radius.
static func _corner(original: Color, near: Vector2, radius: float, inks: Array[Color]) -> Color:
	var result: Color = original
	var rule_middle: float = (RULE_FROM + RULE_TO) / 2.0
	var inner_radius: float = radius / 2.0
	var turn_centre: Vector2 = Vector2.ONE * (rule_middle + inner_radius)
	var half_rule: float = (RULE_TO - RULE_FROM) / 2.0
	if near.x < turn_centre.x and near.y < turn_centre.y:
		var distance: float = (near + Vector2.ONE * 0.5).distance_to(turn_centre)
		var on_rule: float = clampf(half_rule + 0.5 - absf(distance - inner_radius), 0.0, 1.0)
		var in_band: bool = (
			(near.x >= RULE_FROM and near.x < RULE_TO) or (near.y >= RULE_FROM and near.y < RULE_TO)
		)
		if in_band:
			result = inks[2] if distance < inner_radius else inks[1]
		result = result.lerp(inks[0], on_rule)
	var round_centre: Vector2 = Vector2.ONE * radius
	if near.x < radius and near.y < radius:
		var outside: float = (near + Vector2.ONE * 0.5).distance_to(round_centre)
		result.a = original.a * clampf(radius - outside + 0.5, 0.0, 1.0)
	else:
		result.a = original.a
	return result
