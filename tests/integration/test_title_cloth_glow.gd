extends GdUnitTestSuite
## The title cloth's light stays on the cloth (fix 15b, fix 16, fix 17). Lit, the cloth
## has no glow round it: a glow kept off the painting's light paint broke into flecks on the
## clouds behind its top, so the cloth's light is its lit picture, lifted lighter and cut to
## its silhouette as painted, read from the painting at its stage. So the light reaches past
## the silhouette by nothing at eight points round it, the top, the foot, the left, the
## right and the four between, and lies on no hand, arm or thumb that holds it, at the
## corruption stages 0, 4 and 9, at every text size and in both windows, lit and held. The
## silhouette is the cloth: its middle is in it, and no pixel of a hand, an arm or a thumb
## that holds it, nor the banner behind it.

const PAGE: TitlePage = TitlePoster.PAGE
const STAGES: Array[int] = [0, 4, 9]
## How far the cloth's light may reach past its silhouette at any of its eight points, in
## pixels on the screen: none.
const MOST: float = 0.0
## How far short of the silhouette's edge the light may stop, in pixels on the screen: the
## lit picture's box is cut to the cloth's outline, a pixel or so inside its inked edge.
const SHORT: float = 2.0
## Points of the painting round the cloth that are not cloth: the banner's red over its
## top; the fingers of the fist at its upper left and at its upper right, past the corners
## they gather; the thumb of the hand on its foot, which lies over it; and the left arm
## and the right arm that hold it up.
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
## How far a reach is looked for past the silhouette, in its own pixels.
const LOOK: int = 32
## How finely a reach is looked for, in the silhouette's pixels.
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
	# The lit picture comes in at once, so it is read whole.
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
				var where: String = "stage %d, size %d at %s" % [stage, level, screen]
				var cloth: ClothButton = title.cloth()
				cloth.grab_focus()
				_check_reach(cloth, where + " lit", problems)
				cloth.button_pressed = true
				_check_reach(cloth, where + " held", problems)
				cloth.button_pressed = false
				_check_silhouette(title, where, problems)
				checked += 1
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()
	assert_int(checked).is_equal(STAGES.size() * TextSize.count() * ClipCheck.SIZES.size())


## The light's reach past the silhouette at eight points round it, each the way out from
## the cloth's middle: lit, the cloth draws nothing round it and its lit picture shows only
## within the silhouette and within the picture's own box. Along each way the furthest
## pixel the light covers is found, and the furthest pixel of the silhouette: the reach is
## how far the first lies past the second, in pixels on the screen. It is none, and the
## light comes to the silhouette's edge, so the cloth is lit whole.
func _check_reach(cloth: ClothButton, where: String, problems: PackedStringArray) -> void:
	if not cloth.lit() or cloth.lit_share() < 1.0:
		problems.append(where + ": the cloth is not lit")
		return
	if not cloth.find_children("*", "RoomGlow", true, false).is_empty():
		problems.append(where + ": the cloth has a glow round it")
	var clip: Control = cloth.picture_clip()
	if clip.clip_children != CanvasItem.CLIP_CHILDREN_ONLY:
		problems.append(where + ": the lit picture is not cut to the silhouette")
	if not clip.is_ancestor_of(cloth.picture_layer()):
		problems.append(where + ": the lit picture is drawn outside its cut")
	var mask: Image = cloth.silhouette().get_image()
	var lies: Rect2 = cloth.silhouette_rect()
	var scale: float = lies.size.x / mask.get_width()
	# The lit picture's box, in the silhouette's pixels.
	var picture: Rect2 = cloth.picture_on_screen()
	var shown: Rect2 = Rect2(
		(picture.position - cloth.global_position - lies.position) / scale, picture.size / scale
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
			var at: Vector2 = middle + way * along
			if _opaque(mask, Vector2i(at.floor())):
				edge = along
				if shown.has_point(at):
					lit = along
			along += STEP
		reaches.append((lit - edge) * scale)
	if reaches.size() != 8 or reaches.max() > MOST or reaches.min() < -SHORT:
		problems.append("%s: the light reaches %s past the cloth" % [where, str(reaches)])


func _check_silhouette(title: TitleScreen, where: String, problems: PackedStringArray) -> void:
	var cloth: ClothButton = title.cloth()
	var mask: Image = cloth.silhouette().get_image()
	var lies: Rect2 = cloth.silhouette_rect()
	var box: Rect2i = ClothSilhouette.box_of(PAGE.cloth)
	if not _opaque(mask, Vector2i(PAGE.cloth_middle) - box.position):
		problems.append(where + ": the cloth's middle is not in its silhouette")
	for point: Vector2 in NOT_CLOTH:
		if _opaque(mask, Vector2i(point) - box.position):
			problems.append("%s: %s beside the cloth is in its silhouette" % [where, point])
	var on_screen: Rect2 = title.poster().box_on_screen(Rect2(box))
	var off: float = on_screen.position.distance_to(cloth.position + lies.position)
	if off > 0.05:
		problems.append("%s: the silhouette lies %.2f px off the painted cloth" % [where, off])


func _opaque(mask: Image, at: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, mask.get_size()).has_point(at) and mask.get_pixelv(at).a > 0.5
