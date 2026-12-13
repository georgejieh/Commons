extends GdUnitTestSuite
## The title cloth's light stays on the cloth. Lit, the cloth has no glow around it; its light
## is the lit picture, cut to the painted silhouette. The light must not reach past the
## silhouette at eight points around it, nor cover the hands, arms or banner, at corruption
## stages 0, 4 and 9, every text size and both window sizes, lit and held.

const PAGE: TitlePage = TitlePoster.PAGE
const STAGES: Array[int] = [0, 4, 9]
## Largest allowed reach of the cloth's light past its silhouette at any of the eight points,
## in screen pixels.
const MOST: float = 0.0
## Largest allowed gap, in screen pixels, between the light's end and the silhouette's edge;
## the lit picture is cut to the outline, about a pixel inside the inked edge.
const SHORT: float = 2.0
## Painting points around the cloth that are not cloth: the banner above it, the fingers at
## its upper corners, the thumb over its foot and the two arms that hold it up.
const NOT_CLOTH: Array[Vector2] = [
	Vector2(740, 515),
	Vector2(455, 520),
	Vector2(460, 497),
	Vector2(1009, 518),
	Vector2(655, 660),
	Vector2(661, 657),
	Vector2(428, 589),
	Vector2(420, 620),
	Vector2(1000, 610),
	Vector2(985, 660),
]
## How far past the silhouette to search for the light, in silhouette pixels.
const LOOK: int = 32
## Search step along each direction, in silhouette pixels.
const STEP: float = 0.25

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	ArtStages.stage_override = -1
	Settings.set_value("reduced_motion", false)
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_light_stays_on_the_cloth_all_round() -> void:
	var problems: PackedStringArray = []
	var checked: int = 0
	# Reduced motion shows the lit picture at once, so it can be measured whole.
	Settings.set_value("reduced_motion", true)
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		for level: int in TextSize.count():
			for screen: Vector2i in ClipCheck.SIZES:
				Settings.set_value(TextSize.SETTING, level)
				get_tree().root.size = screen
				var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
				await await_idle_frame()
				await await_idle_frame()
				var context: String = "stage %d, size %d at %s" % [stage, level, screen]
				var cloth: ClothButton = title.cloth()
				cloth.grab_focus()
				_check_reach(cloth, context + " lit", problems)
				cloth.button_pressed = true
				_check_reach(cloth, context + " held", problems)
				cloth.button_pressed = false
				_check_silhouette(title, context, problems)
				checked += 1
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()
	assert_int(checked).is_equal(STAGES.size() * TextSize.count() * ClipCheck.SIZES.size())


## Checks the light's reach past the silhouette in eight directions from the cloth's centre.
## Along each direction it finds the furthest lit pixel and the furthest silhouette pixel;
## the reach (in screen pixels) is the first minus the second. It must be zero, and the light
## must come to the silhouette's edge.
func _check_reach(cloth: ClothButton, context: String, problems: PackedStringArray) -> void:
	if not cloth.lit() or cloth.lit_share() < 1.0:
		problems.append(context + ": the cloth is not lit")
		return
	if not cloth.find_children("*", "RoomGlow", true, false).is_empty():
		problems.append(context + ": the cloth has a glow round it")
	var clip: Control = cloth.picture_clip()
	if clip.clip_children != CanvasItem.CLIP_CHILDREN_ONLY:
		problems.append(context + ": the lit picture is not cut to the silhouette")
	if not clip.is_ancestor_of(cloth.picture_layer()):
		problems.append(context + ": the lit picture is drawn outside its cut")
	var mask: Image = cloth.silhouette().get_image()
	var silhouette_on_screen: Rect2 = cloth.silhouette_rect()
	var scale: float = silhouette_on_screen.size.x / mask.get_width()
	# The lit picture's box in silhouette pixels.
	var picture: Rect2 = cloth.picture_on_screen()
	var shown: Rect2 = Rect2(
		(picture.position - cloth.global_position - silhouette_on_screen.position) / scale,
		picture.size / scale
	)
	var box: Rect2i = ClothSilhouette.box_of(PAGE.cloth)
	var middle: Vector2 = PAGE.cloth_middle - Vector2(box.position)
	var reaches: Array[float] = []
	for point: int in 8:
		var way: Vector2 = Vector2.from_angle(point * TAU / 8.0)
		var edge: float = 0.0
		var lit: float = 0.0
		var along: float = 0.0
		while along < mask.get_width() + LOOK:
			var pixel: Vector2 = middle + way * along
			if _opaque(mask, Vector2i(pixel.floor())):
				edge = along
				if shown.has_point(pixel):
					lit = along
			along += STEP
		reaches.append((lit - edge) * scale)
	if reaches.size() != 8 or reaches.max() > MOST or reaches.min() < -SHORT:
		problems.append("%s: the light reaches %s past the cloth" % [context, str(reaches)])


func _check_silhouette(title: TitleScreen, context: String, problems: PackedStringArray) -> void:
	var cloth: ClothButton = title.cloth()
	var mask: Image = cloth.silhouette().get_image()
	var silhouette_on_screen: Rect2 = cloth.silhouette_rect()
	var box: Rect2i = ClothSilhouette.box_of(PAGE.cloth)
	if not _opaque(mask, Vector2i(PAGE.cloth_middle) - box.position):
		problems.append(context + ": the cloth's middle is not in its silhouette")
	for point: Vector2 in NOT_CLOTH:
		if _opaque(mask, Vector2i(point) - box.position):
			problems.append("%s: %s beside the cloth is in its silhouette" % [context, point])
	var on_screen: Rect2 = title.poster().box_on_screen(Rect2(box))
	var off: float = on_screen.position.distance_to(cloth.position + silhouette_on_screen.position)
	if off > 0.05:
		problems.append("%s: the silhouette lies %.2f px off the painted cloth" % [context, off])


func _opaque(mask: Image, pixel: Vector2i) -> bool:
	return (
		Rect2i(Vector2i.ZERO, mask.get_size()).has_point(pixel) and mask.get_pixelv(pixel).a > 0.5
	)
