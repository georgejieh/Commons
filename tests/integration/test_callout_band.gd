extends GdUnitTestSuite
## The banner's cloth spans the screen, so what is shouted on it stands on the screen's
## middle: the word and the line under it are one block, centred by their ink on the band's
## centre line, and a villager's face, tilted with the band, stands with the words as one
## group on the band's middle, wholly inside the trims with cloth over and under it.

const SEED: int = 5101
## How far the ink and the group may stand from the band's middle, in pixels, measured
## along and across the band: a plain box on the screen round a tilted word is not.
const NEAR: float = 1.0
## Shouts as short and as long as the table makes them.
const WORDS: Array[String] = ["Bomb!", "Plan overfulfilled"]

var _app: App
var _was_size: Vector2i
var _face: Texture2D = ImageTexture.create_from_image(
	Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
)


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	Settings.set_value("reduced_motion", true)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_words_and_the_face_stand_on_the_bands_middle() -> void:
	var line: String = tr("callout.overfulfil.sub").format({"times": 9})
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			for tier: Callout.Tier in [Callout.Tier.CUT_IN, Callout.Tier.TAKEOVER]:
				for word: String in WORDS:
					for face: Texture2D in [null, _face]:
						for from_left: bool in [true, false]:
							var where: String = (
								"size %d %s tier %d %s face %s left %s"
								% [level, screen, tier, word, face != null, from_left]
							)
							await _check(word, line, tier, face, from_left, where, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check(
	word: String,
	line: String,
	tier: Callout.Tier,
	face: Texture2D,
	from_left: bool,
	where: String,
	problems: PackedStringArray
) -> void:
	var callout: Callout = auto_free(Callout.new())
	_app.add_child(callout)
	callout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await await_idle_frame()
	callout.shout(word, tier, ScreenKit.RED, line, face, from_left)
	await await_idle_frame()
	var middle: Vector2 = callout.get_global_rect().get_center()
	var along: Vector2 = Vector2.from_angle(Callout.BAND_TILT)
	var across: Vector2 = along.orthogonal()
	var parts: Array[Control] = callout.parts()
	var words: Array[Vector2] = []
	for label: Control in [parts[0], parts[1]]:
		words.append_array(_corners(label, Callout.ink_of(label as Label)))
	var block_along: Vector2 = _span(words, middle, along)
	var block_across: Vector2 = _span(words, middle, across)
	if absf(block_across.x + block_across.y) / 2.0 > NEAR:
		problems.append("%s: the words stand %s across the band" % [where, block_across])
	var group: Vector2 = block_along
	if face != null:
		var picture: Control = parts[2]
		var painted: Array[Vector2] = _corners(picture, Rect2(Vector2.ZERO, picture.size))
		var face_across: Vector2 = _span(painted, middle, across)
		var room: float = Callout.BAND_HEIGHT[tier] / 2.0 - 3.0 * Callout.EDGE - 10.0
		if face_across.x < -room - 0.5 or face_across.y > room + 0.5:
			problems.append("%s: the face spans %s across, room %.1f" % [where, face_across, room])
		if absf(face_across.x + face_across.y) / 2.0 > NEAR:
			problems.append("%s: the face stands %s across the band" % [where, face_across])
		var face_along: Vector2 = _span(painted, middle, along)
		group = Vector2(minf(group.x, face_along.x), maxf(group.y, face_along.y))
		if not is_equal_approx(picture.rotation, Callout.BAND_TILT):
			problems.append("%s: the face is not tilted with the band" % where)
	if absf(group.x + group.y) / 2.0 > NEAR:
		problems.append("%s: the group spans %s along the band" % [where, group])
	callout.queue_free()


## The corners of a box in a control's own pixels, on screen as the control is turned.
func _corners(thing: Control, box: Rect2) -> Array[Vector2]:
	var turn: Transform2D = thing.get_global_transform()
	return [
		turn * box.position,
		turn * Vector2(box.end.x, box.position.y),
		turn * box.end,
		turn * Vector2(box.position.x, box.end.y),
	]


## How far the points reach either way along a direction from a middle: (least, most).
func _span(points: Array[Vector2], middle: Vector2, direction: Vector2) -> Vector2:
	var least: float = INF
	var most: float = -INF
	for point: Vector2 in points:
		var reach: float = (point - middle).dot(direction)
		least = minf(least, reach)
		most = maxf(most, reach)
	return Vector2(least, most)
