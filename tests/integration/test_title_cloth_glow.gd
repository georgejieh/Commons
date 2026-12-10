extends GdUnitTestSuite
## The title cloth's glow follows the cloth (fix 15b): it is drawn from the cloth's own
## silhouette as painted, read from the painting at its stage, so its reach past that
## silhouette is the same on all four sides within MOST px, by paint, at the corruption
## stages 0, 4 and 9, at every text size and in both windows. The silhouette is the cloth:
## its middle is in it, and a fist that holds it and the banner behind it are not.

const PAGE: TitlePage = TitlePoster.PAGE
const STAGES: Array[int] = [0, 4, 9]
## How far apart the glow's reaches past the cloth on its four sides may be, in pixels.
const MOST: float = 2.0
## How strong a copy of the shape must be to count as lighting a pixel.
const SHOWS: float = 0.01
## Points of the painting in the box round the cloth that are not cloth: the knuckles of
## the fist at its upper left, and the banner's red over its top.
const NOT_CLOTH: Array[Vector2] = [Vector2(455, 520), Vector2(740, 515)]

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	ArtStages.stage_override = -1
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


## The box the mask's opaque pixels fill, in the mask's pixels.
func _filled(mask: Image) -> Rect2:
	var used: Rect2i = mask.get_used_rect()
	return Rect2(used)


func test_the_glow_reaches_as_far_past_the_cloth_on_every_side() -> void:
	var problems: PackedStringArray = []
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		for level: int in TextSize.count():
			for screen: Vector2i in ClipCheck.SIZES:
				Settings.set_value(TextSize.SETTING, level)
				get_tree().root.size = screen
				var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
				await await_idle_frame()
				await await_idle_frame()
				var where: String = "stage %d, size %d at %s" % [stage, level, screen]
				_check(title, where, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check(title: TitleScreen, where: String, problems: PackedStringArray) -> void:
	var cloth: ClothButton = title.cloth()
	var poster: TitlePoster = title.poster()
	var mask: Image = cloth.silhouette().get_image()
	var lies: Rect2 = cloth.silhouette_rect()
	var scale: Vector2 = lies.size / Vector2(mask.get_size())
	var filled: Rect2 = _filled(mask)
	var shape: Rect2 = Rect2(lies.position + filled.position * scale, filled.size * scale)
	var glow: Rect2 = shape
	for copy: Vector3 in cloth.glow().copies():
		if copy.z >= SHOWS:
			var moved: Vector2 = Vector2(copy.x, copy.y) * cloth.glow_far()
			glow = glow.merge(Rect2(shape.position + moved, shape.size))
	var reaches: Array[float] = [
		shape.position.x - glow.position.x,
		shape.position.y - glow.position.y,
		glow.end.x - shape.end.x,
		glow.end.y - shape.end.y,
	]
	if reaches.max() - reaches.min() > MOST:
		problems.append(
			"%s: the glow reaches %s past the cloth (left, top, right, foot)" % [where, reaches]
		)
	# The silhouette is the cloth, and the cloth only.
	var box: Rect2i = ClothSilhouette.box_of(PAGE.cloth)
	if mask.get_pixelv(Vector2i(PAGE.cloth_middle) - box.position).a < 0.5:
		problems.append(where + ": the cloth's middle is not in its silhouette")
	for point: Vector2 in NOT_CLOTH:
		var at: Vector2i = Vector2i(point) - box.position
		if Rect2i(Vector2i.ZERO, mask.get_size()).has_point(at) and mask.get_pixelv(at).a > 0.5:
			problems.append("%s: %s beside the cloth is in its silhouette" % [where, point])
	var on_screen: Rect2 = poster.box_on_screen(Rect2(box))
	var off: float = on_screen.position.distance_to(cloth.position + lies.position)
	if off > 0.05:
		problems.append("%s: the silhouette lies %.2f px off the painted cloth" % [where, off])
