extends GdUnitTestSuite
## The banner's cloth spans the screen, so what is shouted on it stands on the screen's
## middle: the word and the line under it are one block, centred by their ink on the band's
## centre line, and a villager's face, tilted with the band, stands with the words as one
## group on the band's middle, wholly inside the trims with cloth over and under it. Every
## banner kind the table shouts holds it at every text size, with its line and without
## (fix 17). A face is a photograph with a paper edge, and the paper is its painted edge
## (fix 19). A group is measured as the eye takes it, by paint: the words' ink with the
## outline the font's rasteriser strokes round it, read from the outlined glyphs themselves
## (fix 19: a share of the outline size taken for it stood CALL! with its face 2 px off
## along the band, 5 px on the screen).

const SEED: int = 5101
## How far the ink and the group may stand from the band's middle, in pixels, measured
## along and across the band: a plain box on the screen round a tilted word is not.
const NEAR: float = 1.0
## The band's cloth kept clear over and under a picture on it, in pixels.
const TRIM_CLOTH: float = 10.0
## Shouts as short and as long as the table makes them.
const WORDS: Array[String] = ["Bomb!", "Plan overfulfilled"]
## Every banner the table shouts: its word's key, its line's key ("" for none) and its tier.
const KINDS: Array[Array] = [
	["callout.call", "callout.call.sub", Callout.Tier.CUT_IN],
	["callout.grab", "callout.grab.you", Callout.Tier.CUT_IN],
	["callout.audit", "", Callout.Tier.CUT_IN],
	["callout.seizure", "callout.seizure.sub", Callout.Tier.CUT_IN],
	["callout.plot_seized", "callout.plot_seized.sub", Callout.Tier.CUT_IN],
	["callout.call", "callout.wild.sub.two", Callout.Tier.CUT_IN],
	["callout.bomb", "", Callout.Tier.TAKEOVER],
	["callout.rocket", "callout.call.sub", Callout.Tier.TAKEOVER],
	["callout.won", "", Callout.Tier.TAKEOVER],
	["callout.lost", "callout.quota.sub", Callout.Tier.TAKEOVER],
	["callout.quota.met", "callout.quota.sub", Callout.Tier.TAKEOVER],
	["callout.quota.missed", "callout.quota.sub", Callout.Tier.TAKEOVER],
	["callout.overfulfil", "callout.overfulfil.sub", Callout.Tier.TAKEOVER],
	["callout.stake.won", "callout.stake.won.sub", Callout.Tier.TAKEOVER],
	["callout.stake.lost", "callout.stake.lost.sub", Callout.Tier.TAKEOVER],
]
## The lines a round's result may stand with, under its word and over its hint.
const RESULT_LINES: Array[String] = [
	"banner.rent", "banner.rent.you", "banner.seized", "banner.seized.you"
]
## What a line's places are filled with: as long as the table fills them.
const FILLS: Dictionary = {
	"name": "Comrade Ouyang",
	"progress": "99.9K",
	"target": "99.9K",
	"times": 9,
	"amount": "99.9K",
	"card": "Red Joker",
	"ranks": "10 and K",
}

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


func test_every_banner_kind_stands_on_the_bands_middle() -> void:
	var problems: PackedStringArray = []
	var checked: int = 0
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			for kind: Array in KINDS:
				var word_key: String = kind[0]
				var line_key: String = kind[1]
				var word: String = tr(word_key)
				var line: String = tr(line_key).format(FILLS) if not line_key.is_empty() else ""
				var tier: Callout.Tier = kind[2]
				for face: Texture2D in [null, _face]:
					for from_left: bool in [true, false]:
						var where: String = (
							"size %d %s %s/%s face %s left %s"
							% [level, screen, word_key, line_key, face != null, from_left]
						)
						await _check(word, line, tier, face, from_left, where, problems)
						checked += 1
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()
	assert_int(checked).is_equal(TextSize.count() * ClipCheck.SIZES.size() * KINDS.size() * 4)


## The round's result stands with a third line, how to go on, under who paid whom (ADR
## 0047): the word, the line and the hint stand as one block on the band's middle, wholly
## between its trims with cloth over and under, at every text size in both windows, with
## each line the result is given at the largest amount and the hint for the keys and for
## a pad.
func test_the_results_three_lines_stand_on_the_band() -> void:
	var problems: PackedStringArray = []
	var hints: Array[String] = [
		tr("banner.go_on").format({"key": ResultBanner.confirm_key()}),
		tr("banner.go_on.pad").format({"button": tr("controls.pad.a")}),
	]
	var checked: int = 0
	var fill: Dictionary = {"amount": "999.9T", "name": FILLS["name"]}
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			for word_key: String in ["callout.won", "callout.lost"]:
				for line_key: String in RESULT_LINES:
					var line: String = tr(line_key).format(fill)
					for hint: String in hints:
						var where: String = "size %d %s %s %s" % [level, screen, word_key, line]
						var word: String = tr(word_key)
						var tier: Callout.Tier = Callout.Tier.TAKEOVER
						await _check(word, line, tier, null, true, where, problems, hint)
						checked += 1
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()
	var lines: int = 2 * RESULT_LINES.size() * hints.size()
	assert_int(checked).is_equal(TextSize.count() * ClipCheck.SIZES.size() * lines)


## Reduced motion drops the banner's motion, never the time to read it (render 23: a still
## banner stood a third of its hold, 0.28 s for a cut-in, and Plot Seized's line is the only
## place the card lost is named): it stands as long as the show takes with motion, and is
## still up once the hold alone has passed.
func test_a_still_banner_stands_as_long_as_a_moving_one() -> void:
	var callout: Callout = auto_free(Callout.new())
	_app.add_child(callout)
	callout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await await_idle_frame()
	for tier: Callout.Tier in [Callout.Tier.CUT_IN, Callout.Tier.TAKEOVER]:
		var still: float = callout.shout("Bomb!", tier, ScreenKit.RED)
		Settings.set_value("reduced_motion", false)
		var moving: float = Callout.seconds_for(tier)
		Settings.set_value("reduced_motion", true)
		assert_float(still).is_equal(moving)
		# Timed: that the still banner outlasts the hold is seen only once the hold has passed.
		await get_tree().create_timer(Callout.HOLD[tier]).timeout
		assert_bool(callout.is_showing()).is_true()
		var down: Callable = func() -> bool: return not callout.is_showing()
		await TestWait.until(self, down, "the still banner to come down")


## Plot Seized holds up the torn card on the band as a face is held (fix 18: it stood
## upright about 120 px out of the band's top and the group centred 169 px left of the
## middle): played through the table's own beat, once the card has torn, both halves are
## tilted with the band, wholly between the trims with TRIM_CLOTH of cloth over and under
## every corner, the card whole across them with its tear between, and the halves and the
## words stand as one group on the band's middle, at every text size in both windows.
func test_the_torn_card_stands_on_the_band() -> void:
	Settings.set_value("reduced_motion", false)
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			for _frame: int in 3:
				await await_idle_frame()
			table.skip_events()
			var named: String = "%d,%d" % [Ranks.QUEEN, 1]
			var seized: RunEvent = RunEvent.new(
				RunEvent.Type.PLOT_SEIZED, Seats.PLAYER, CardInstance.FIRST_PLOT_ID, 0.0, named
			)
			table.debuff_beats.on_event(seized, false)
			var torn: TornCard = table.debuff_beats.torn
			var parted: Callable = func() -> bool: return torn.parted() >= 1.0
			await TestWait.until(self, parted, "the seized card to tear")
			var where: String = "size %d %s" % [level, screen]
			_check_torn(table.moments.callout, table.debuff_beats.torn, where, problems)
			table.moments.callout.dismiss()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check_torn(
	callout: Callout, torn: TornCard, where: String, problems: PackedStringArray
) -> void:
	if not callout.is_showing():
		problems.append("%s: the banner is down" % where)
		return
	var middle: Vector2 = callout.get_global_rect().get_center()
	var along: Vector2 = Vector2.from_angle(Callout.BAND_TILT)
	var across: Vector2 = along.orthogonal()
	var parts: Array[Control] = callout.parts()
	var points: Array[Vector2] = []
	for label: Control in [parts[0], parts[1]]:
		if not (label as Label).text.is_empty():
			points.append_array(_corners(label, _paint(label as Label)))
	var room: float = (
		Callout.BAND_HEIGHT[Callout.Tier.CUT_IN] / 2.0 - 3.0 * Callout.EDGE - TRIM_CLOTH
	)
	var halves: Array[Control] = torn.halves()
	var spans: Array[Vector2] = []
	for half: Control in halves:
		if not half.is_visible_in_tree() or half.modulate.a < 0.5:
			problems.append("%s: a half of the torn card is not shown" % where)
			return
		var painted: Array[Vector2] = _corners(half, Rect2(Vector2.ZERO, half.size))
		var span: Vector2 = _span(painted, middle, across)
		if span.x < -room - 0.5 or span.y > room + 0.5:
			problems.append("%s: a half spans %s across, room %.1f" % [where, span, room])
		if not is_equal_approx(half.get_global_transform().get_rotation(), Callout.BAND_TILT):
			problems.append("%s: a half is not tilted with the band" % where)
		spans.append(_span(painted, middle, along))
		points.append_array(painted)
	if spans.size() == 2 and spans[1].x - spans[0].y < 1.0:
		problems.append("%s: no tear between the halves %s %s" % [where, spans[0], spans[1]])
	var group: Vector2 = _span(points, middle, along)
	if absf(group.x + group.y) / 2.0 > NEAR:
		problems.append("%s: the card and the words span %s along the band" % [where, group])


func _check(
	word: String,
	line: String,
	tier: Callout.Tier,
	face: Texture2D,
	from_left: bool,
	where: String,
	problems: PackedStringArray,
	hint: String = ""
) -> void:
	var callout: Callout = auto_free(Callout.new())
	_app.add_child(callout)
	callout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await await_idle_frame()
	callout.shout(word, tier, ScreenKit.RED, line, face, from_left, Vector2.ZERO, hint)
	await await_idle_frame()
	var middle: Vector2 = callout.get_global_rect().get_center()
	var along: Vector2 = Vector2.from_angle(Callout.BAND_TILT)
	var across: Vector2 = along.orthogonal()
	var parts: Array[Control] = callout.parts()
	var words: Array[Vector2] = []
	var painted_words: Array[Vector2] = []
	for label: Control in [parts[0], parts[1], parts[3]]:
		if not (label as Label).text.is_empty():
			words.append_array(_corners(label, TypeInk.of_label(label as Label)))
			painted_words.append_array(_corners(label, _paint(label as Label)))
	var block_along: Vector2 = _span(words, middle, along)
	var block_across: Vector2 = _span(words, middle, across)
	if absf(block_across.x + block_across.y) / 2.0 > NEAR:
		problems.append("%s: the words stand %s across the band" % [where, block_across])
	var band: float = Callout.BAND_HEIGHT[tier] / 2.0 - 3.0 * Callout.EDGE - TRIM_CLOTH
	var reach: Vector2 = _span(painted_words, middle, across)
	if not hint.is_empty() and (reach.x < -band - 0.5 or reach.y > band + 0.5):
		problems.append("%s: the lines span %s across, room %.1f" % [where, reach, band])
	# A face's group is judged by paint, the words' outline with them, as the eye takes it.
	var group: Vector2 = _span(painted_words, middle, along) if face != null else block_along
	if face != null:
		var picture: BannerPhoto = parts[2] as BannerPhoto
		_check_edge(picture, tier, where, problems)
		var painted: Array[Vector2] = _on_screen(picture, picture.outline())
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


## A face is a printed photograph (fix 19: a bare square of the portrait let its red sun
## run into the red band): the picture stands inside a paper edge on every side, 5 px on a
## cut-in's and as much of the side on a takeover's (fix 20: 4 px, which the wear could not
## wander in), and the paper is painted round it.
func _check_edge(
	photo: BannerPhoto, tier: Callout.Tier, where: String, problems: PackedStringArray
) -> void:
	var side: float = Callout.face_size(tier)
	if not photo.size.is_equal_approx(Vector2.ONE * side):
		problems.append("%s: the photograph is %s, not %.1f square" % [where, photo.size, side])
	var edge: float = BannerPhoto.edge_for(side)
	if tier == Callout.Tier.CUT_IN and not is_equal_approx(edge, 5.0):
		problems.append("%s: a cut-in's photograph has a %.2f px edge" % [where, edge])
	var inner: Rect2 = photo.picture.get_rect()
	var expected: Rect2 = Rect2(Vector2.ZERO, photo.size).grow(-edge)
	if (
		not inner.position.is_equal_approx(expected.position)
		or not inner.size.is_equal_approx(expected.size)
	):
		problems.append("%s: the picture is %s inside its paper, not %s" % [where, inner, expected])
	var paper: Rect2 = Rect2(photo.outline()[0], Vector2.ZERO)
	for point: Vector2 in photo.outline():
		paper = paper.expand(point)
	if (
		not paper.grow(0.01).encloses(inner)
		or paper.size.x < side - 2.0 * BannerPhoto.WANDER.y - 1.0
	):
		problems.append(
			"%s: the paper %s does not run round the picture %s" % [where, paper, inner]
		)


## Points in a control's own pixels, on screen as the control is turned.
func _on_screen(thing: Control, points: PackedVector2Array) -> Array[Vector2]:
	var turn: Transform2D = thing.get_global_transform()
	var placed: Array[Vector2] = []
	for point: Vector2 in points:
		placed.append(turn * point)
	return placed


## The box a label's paint fills in its own pixels, before its tilt: its glyphs as the
## font strokes them at the label's outline size, outline and all, merged.
func _paint(label: Label) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var line: TextLine = TextLine.new()
	line.add_string(label.text, font, px)
	var paint: Rect2 = TypeInk.box(line.get_rid(), label.get_theme_constant("outline_size"))
	var offset: Vector2 = label.get_theme_stylebox("normal").get_offset()
	return Rect2(paint.position + offset + Vector2(0.0, font.get_ascent(px)), paint.size)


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
