class_name ClothArt
extends RefCounted
## The title's cloth as it is painted (ADR 0045), for tests that read its pictures: the
## box that holds it, the cloth at a stage in each of its states, and how light a part of
## a picture is.

const PAGE: TitlePage = TitlePoster.PAGE


## The box that holds the cloth's outline on its painting.
static func box() -> Rect2:
	var made: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		made = made.expand(point)
	return made


## The cloth as it is painted at a stage, in each of its states: at rest ("rest"), and
## under each lit picture, by its part's name. Leaves the stage forced.
static func grounds(stage: int) -> Dictionary[String, Image]:
	ArtStages.stage_override = stage
	var rest: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
	rest = rest.get_region(Rect2i(box()))
	rest.convert(Image.FORMAT_RGBA8)
	var made: Dictionary[String, Image] = {"rest": rest}
	for part: String in [RoomParts.CLOTH_LIT, RoomParts.CLOTH_GLOW]:
		var lit: Image = RoomKit.art(part).get_image()
		lit.convert(Image.FORMAT_RGBA8)
		var over: Image = rest.duplicate()
		over.blend_rect(lit, Rect2i(Vector2i.ZERO, lit.get_size()), Vector2i.ZERO)
		made[part] = over
	return made


## How light a box of a picture is on the average, from 0 to 1.
static func light(picture: Image, area: Rect2i) -> float:
	var sum: float = 0.0
	var seen: int = 0
	for x: int in range(area.position.x, area.end.x, maxi(mini(area.size.x, 3), 1)):
		for y: int in range(area.position.y, area.end.y, 3):
			sum += picture.get_pixel(x, y).get_luminance()
			seen += 1
	return sum / seen
