class_name ClothArt
extends RefCounted
## Reads the title cloth's painted pictures for tests: its bounding box, its states at a
## stage, and the lightness of regions.

const PAGE: TitlePage = TitlePoster.PAGE


## Returns the bounding box of the cloth's outline on the title painting.
static func box() -> Rect2:
	var bounds: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		bounds = bounds.expand(point)
	return bounds


## Returns the cloth painted at `stage`: "rest", plus each lit state keyed by its part's
## name. Leaves `ArtStages.stage_override` set.
static func grounds(stage: int) -> Dictionary[String, Image]:
	ArtStages.stage_override = stage
	var rest: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
	rest = rest.get_region(Rect2i(box()))
	rest.convert(Image.FORMAT_RGBA8)
	var pictures: Dictionary[String, Image] = {"rest": rest}
	for part: String in [RoomParts.CLOTH_GLOW]:
		var lit: Image = RoomKit.art(part).get_image()
		lit.convert(Image.FORMAT_RGBA8)
		var blended: Image = rest.duplicate()
		blended.blend_rect(lit, Rect2i(Vector2i.ZERO, lit.get_size()), Vector2i.ZERO)
		pictures[part] = blended
	return pictures


## Returns the average luminance of `area` of `picture`, from 0 to 1.
static func light(picture: Image, area: Rect2i) -> float:
	var sum: float = 0.0
	var seen: int = 0
	for x: int in range(area.position.x, area.end.x, maxi(mini(area.size.x, 3), 1)):
		for y: int in range(area.position.y, area.end.y, 3):
			sum += picture.get_pixel(x, y).get_luminance()
			seen += 1
	return sum / seen


## Returns the correlation of two lightness lists, point for point: 1 when they rise and
## fall together, 0 when unrelated.
static func follows(these: PackedFloat32Array, those: PackedFloat32Array) -> float:
	var count: int = these.size()
	var mean_these: float = 0.0
	var mean_those: float = 0.0
	for index: int in count:
		mean_these += these[index] / count
		mean_those += those[index] / count
	var both: float = 0.0
	var spread_these: float = 0.0
	var spread_those: float = 0.0
	for index: int in count:
		both += (these[index] - mean_these) * (those[index] - mean_those)
		spread_these += (these[index] - mean_these) ** 2
		spread_those += (those[index] - mean_those) ** 2
	return both / sqrt(spread_these * spread_those)
