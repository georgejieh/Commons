extends GdUnitTestSuite
## The title cloth's glow follows the cloth (fix 15b, fix 16): it is drawn from the cloth's
## own silhouette as painted, read from the painting at its stage, so its reach past that
## silhouette is the same within MOST px at eight points round it, the top, the foot, the
## left, the right and the four between, by paint, at the corruption stages 0, 4 and 9, at
## the first text size and in both windows, lit and held. The silhouette is the cloth: its
## middle is in it, and no pixel of a hand that holds it, nor the banner behind it.

const PAGE: TitlePage = TitlePoster.PAGE
const STAGES: Array[int] = [0, 4, 9]
## How far apart the glow's reaches past the cloth at its eight points may be, in pixels.
const MOST: float = 2.0
## How strong a copy of the shape must be to count as lighting a pixel.
const SHOWS: float = 0.01
## Points of the painting in the box round the cloth that are not cloth: the banner's red
## over its top; the fingers of the fist at its upper left and at its upper right, past
## the corners they gather; and the thumb of the hand on its foot, which lies over it.
const NOT_CLOTH: Array[Vector2] = [
	Vector2(740, 515),
	Vector2(455, 520),
	Vector2(460, 497),
	Vector2(1009, 518),
	Vector2(655, 660),
	Vector2(661, 657),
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
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_glow_reaches_as_far_past_the_cloth_all_round() -> void:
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
				var cloth: ClothButton = title.cloth()
				# The text size moves nothing on the painting, so the reach is read at one.
				if level == 0:
					cloth.grab_focus()
					_check_reach(cloth, where + " lit", problems)
					cloth.button_pressed = true
					_check_reach(cloth, where + " held", problems)
					cloth.button_pressed = false
				_check_silhouette(title, where, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The glow's reach past the silhouette at eight points round it, each the way out from the
## cloth's middle: the furthest point a copy that shows lights, how far that is from the
## nearest pixel of the silhouette, in pixels on the screen. Pixels are read as squares and
## the copies at their own offsets, so the reach is the glow's to a quarter pixel.
func _check_reach(cloth: ClothButton, where: String, problems: PackedStringArray) -> void:
	if not cloth.glow().lit():
		problems.append(where + ": the cloth is not lit")
		return
	var mask: Image = cloth.silhouette().get_image()
	var scale: float = cloth.silhouette_rect().size.x / mask.get_width()
	var shifts: Array[Vector2] = []
	for copy: Vector3 in cloth.glow().copies():
		if copy.z >= SHOWS:
			shifts.append(Vector2(copy.x, copy.y) * cloth.glow_far() / scale)
	var box: Rect2i = ClothSilhouette.box_of(PAGE.cloth)
	var middle: Vector2 = PAGE.cloth_middle - Vector2(box.position)
	var reaches: Array[float] = []
	for point: int in 8:
		var way: Vector2 = Vector2.from_angle(point * TAU / 8.0)
		var edge: float = 0.0
		var along: float = 0.0
		while along < mask.get_width() + LOOK:
			if _opaque(mask, Vector2i((middle + way * along).floor())):
				edge = along
			along += STEP
		var out: float = edge
		along = edge
		while along < edge + LOOK:
			along += STEP
			if _lit(mask, middle + way * along, shifts):
				out = along
		reaches.append(_nearest(mask, middle + way * out) * scale)
	if reaches.max() - reaches.min() > MOST:
		problems.append("%s: the glow reaches %s past the cloth" % [where, str(reaches)])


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


## True if a copy of the silhouette, moved by one of shifts, covers at.
func _lit(mask: Image, at: Vector2, shifts: Array[Vector2]) -> bool:
	for shift: Vector2 in shifts:
		if _opaque(mask, Vector2i((at - shift).floor())):
			return true
	return false


## How far at is from the nearest pixel of the silhouette, each pixel a square, in its
## pixels.
func _nearest(mask: Image, at: Vector2) -> float:
	var best: float = INF
	var home: Vector2i = Vector2i(at.floor())
	for dy: int in range(-LOOK, LOOK + 1):
		for dx: int in range(-LOOK, LOOK + 1):
			var pixel: Vector2i = home + Vector2i(dx, dy)
			if _opaque(mask, pixel):
				var gap: Vector2 = (Vector2(pixel) - at).max(at - Vector2(pixel + Vector2i.ONE))
				best = minf(best, gap.max(Vector2.ZERO).length())
	return best
