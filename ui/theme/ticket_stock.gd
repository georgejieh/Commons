class_name TicketStock
extends RefCounted
## The card stock every ticket button is cut from: the sheet's paper scaled down, its four
## corners rounded to the desk plate's corner (UiStyle.plate_radius) and the ruled border
## printed inside it turned with them, so no ticket is the one square thing on a screen of
## round brass plates. The corners lie inside the stylebox's unstretched margin, so they
## are drawn at this size on every button.

## The first column (and row) of the printed rule, in the scaled stock's pixels.
const RULE_FROM: int = 4
## The column (and row) just past the printed rule, in the scaled stock's pixels.
const RULE_TO: int = 7
## How far in from a side the paper outside the rule is sampled, in pixels.
const MARGIN_AT: int = 2
## How far in from a side the paper inside the rule is sampled, in pixels.
const INNER_AT: int = 9
## How many pixels along a side each paper and ink sample averages.
const SAMPLE_RUN: int = 20


## The stock scaled from paper by scale, its corners cut round at radius pixels.
static func cut(paper: Texture2D, scale: float, radius: float) -> ImageTexture:
	var image: Image = paper.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var small: Vector2i = Vector2i(Vector2(image.get_size()) * scale)
	image.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
	var inks: Array[Color] = _inks(image)
	for y: int in small.y:
		for x: int in small.x:
			var near: Vector2 = Vector2(mini(x, small.x - 1 - x), mini(y, small.y - 1 - y))
			if near.x < RULE_TO + radius and near.y < RULE_TO + radius:
				image.set_pixelv(Vector2i(x, y), _corner(image.get_pixel(x, y), near, radius, inks))
	return ImageTexture.create_from_image(image)


## The rule's ink, the paper outside it and the paper inside it, sampled down the left
## side's middle.
static func _inks(image: Image) -> Array[Color]:
	var made: Array[Color] = []
	var first: int = floori((image.get_height() - SAMPLE_RUN) / 2.0)
	for column: int in [floori((RULE_FROM + RULE_TO) / 2.0), MARGIN_AT, INNER_AT]:
		var sum: Color = Color(0, 0, 0, 0)
		for step: int in SAMPLE_RUN:
			sum += image.get_pixel(column, first + step)
		made.append(sum / float(SAMPLE_RUN))
	return made


## One corner pixel, near its corner by near: outside the round face it fades out, and the
## printed rule's square turn becomes an arc of half the corner's radius, the plate's own
## rounder inner rule, with plain paper where the square turn was.
static func _corner(was: Color, near: Vector2, radius: float, inks: Array[Color]) -> Color:
	var made: Color = was
	var middle: float = (RULE_FROM + RULE_TO) / 2.0
	var bend: float = radius / 2.0
	var turn: Vector2 = Vector2.ONE * (middle + bend)
	var half: float = (RULE_TO - RULE_FROM) / 2.0
	if near.x < turn.x and near.y < turn.y:
		var off: float = (near + Vector2.ONE * 0.5).distance_to(turn)
		var on_rule: float = clampf(half + 0.5 - absf(off - bend), 0.0, 1.0)
		var in_band: bool = (
			(near.x >= RULE_FROM and near.x < RULE_TO) or (near.y >= RULE_FROM and near.y < RULE_TO)
		)
		if in_band:
			made = inks[2] if off < bend else inks[1]
		made = made.lerp(inks[0], on_rule)
	var round_at: Vector2 = Vector2.ONE * radius
	if near.x < radius and near.y < radius:
		var out: float = (near + Vector2.ONE * 0.5).distance_to(round_at)
		made.a = was.a * clampf(radius - out + 0.5, 0.0, 1.0)
	else:
		made.a = was.a
	return made
