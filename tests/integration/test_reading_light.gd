extends GdUnitTestSuite
## The words the player must read keep their contrast floor at every stage (ADR 0035): the
## full-screen pass is told where their papers lie, lets its dark down there no lower than
## ReadingLight.FLOOR, and changes nothing at a clean stage 0. The contrast is computed
## from the colours: the label's paper as it renders at stage 0 (PLATE), scaled by the
## label art's mean colour at the stage and by the pass's light at the plate's darkest
## corner, against the label's ink laid on it. Grain is left out, as it averages out and
## is held to a clean board's on the papers; so is the pass's warmth and greying, which
## keep a colour's luminance near enough.

## The label's paper as it renders under the lamp at stage 0 (cloud frame
## 48_table_focus_play, playtest/table-2), as in test_desk_controls.
const PLATE: Color = Color8(232, 192, 127)
## The stages computed: clean, the middle and the last.
const STAGES: Array[int] = [0, 4, 9]
## A ready control's words with no horror showing, and at the darkest of any horror.
const CALM_FLOOR: float = 4.5
const HORROR_FLOOR: float = 3.0
## A refused control's words, at every stage.
const REFUSED_FLOOR: float = 3.0

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	ArtStages.stage_override = -1
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


func _reading(table: TableScreen) -> ReadingLight:
	for child: Node in table.get_children():
		if child is ReadingLight:
			return child as ReadingLight
	return null


func test_the_pass_holds_the_reading_papers_and_lets_them_go() -> void:
	var table: TableScreen = await _table()
	var reading: ReadingLight = _reading(table)
	assert_object(reading).is_not_null()
	var post: ShaderMaterial = _app.post.material()
	var count: int = int(post.get_shader_parameter("reading_count"))
	assert_int(count).is_equal(reading.rects().size())
	# Every control, Menu, the calendar, the Quota, the coupons and the ledger.
	assert_int(reading.papers.size()).is_equal(14)
	assert_int(count).is_greater(0)
	_app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	assert_int(int(post.get_shader_parameter("reading_count"))).is_equal(0)


## At a clean stage 0 no reading paper stands darker, grainier or more misregistered than
## the pass lets it, so the pass draws them as it did before.
func test_nothing_changes_at_a_clean_stage_0() -> void:
	ArtStages.stage_override = 0
	var table: TableScreen = await _table()
	table.dread.force(0, 0, false, 0)
	await await_idle_frame()
	var post: ShaderMaterial = _app.post.material()
	var grain: float = float(post.get_shader_parameter("grain"))
	var misregistration: float = float(post.get_shader_parameter("misregistration"))
	var slack: float = 0.0001
	assert_float(grain).is_less_equal(float(post.get_shader_parameter("reading_grain")) + slack)
	assert_float(misregistration).is_less_equal(
		float(post.get_shader_parameter("reading_misregistration")) + slack
	)
	for paper: Vector4 in _reading(table).rects():
		var light: float = _darkest(paper, post)
		assert_float(light).override_failure_message(str(paper)).is_greater_equal(
			ReadingLight.FLOOR
		)


func test_the_controls_words_keep_their_floor_at_every_stage() -> void:
	var clean: Color = Color.BLACK
	var problems: PackedStringArray = []
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var table: TableScreen = await _table()
		var art: Color = _mean(RoomKit.art(RoomParts.LABEL))
		if stage == 0:
			clean = art
		var paper: Color = Color(
			PLATE.srgb_to_linear() * Color(art.r / clean.r, art.g / clean.g, art.b / clean.b)
		)
		var post: ShaderMaterial = _app.post.material()
		table.dread.force(0, 0, false, stage)
		await await_idle_frame()
		var lit: Dictionary[String, float] = _lights(table, post)
		table.dread.force(100, 100, false, stage)
		await await_idle_frame()
		var dark: Dictionary[String, float] = _lights(table, post)
		for thing: PropButton in _things(table):
			var ink: Color = thing.get_theme_color("font_color")
			var refused: Color = thing.get_theme_color("font_disabled_color")
			var where: String = "stage %d %s" % [stage, thing.text]
			_floor(problems, where + " calm", _ratio(paper, ink, lit[thing.text]), CALM_FLOOR)
			_floor(problems, where + " horror", _ratio(paper, ink, dark[thing.text]), HORROR_FLOOR)
			var spent: float = _ratio(paper, refused, lit[thing.text])
			_floor(problems, where + " refused", spent, REFUSED_FLOOR)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _things(table: TableScreen) -> Array[PropButton]:
	var made: Array[PropButton] = []
	for paper: Control in _reading(table).papers:
		var thing: PropButton = paper as PropButton
		if thing != null and thing.is_visible_in_tree() and not thing.text.is_empty():
			made.append(thing)
	return made


## Each thing's light against its light at a clean stage 0, by its words.
func _lights(table: TableScreen, post: ShaderMaterial) -> Dictionary[String, float]:
	var made: Dictionary[String, float] = {}
	var screen: Vector2 = table.get_viewport().get_visible_rect().size
	for thing: PropButton in _things(table):
		var box: Rect2 = ReadingLight.paper_rect(thing)
		var paper: Vector4 = Vector4(
			box.position.x / screen.x,
			box.position.y / screen.y,
			box.end.x / screen.x,
			box.end.y / screen.y
		)
		var clean: float = _darkest(paper, null)
		made[thing.text] = maxf(_darkest(paper, post), ReadingLight.FLOOR) / clean
	return made


## The pass's light at a paper's darkest corner, with post's vignette and dread, or a
## clean stage 0's with none.
func _darkest(paper: Vector4, post: ShaderMaterial) -> float:
	var vignette: float = 0.55 if post == null else float(post.get_shader_parameter("vignette"))
	var dread: float = 0.0 if post == null else float(post.get_shader_parameter("dread"))
	var least: float = 1.0
	for corner: Vector2 in [
		Vector2(paper.x, paper.y),
		Vector2(paper.z, paper.y),
		Vector2(paper.x, paper.w),
		Vector2(paper.z, paper.w)
	]:
		var centered: Vector2 = (corner - Vector2(0.5, 0.5)) * Vector2(1.0, 0.8)
		var edge: float = smoothstep(0.85 - dread * 0.3, 0.2, centered.length())
		least = minf(least, lerpf(1.0, edge, vignette + dread * 0.4))
	return least


## The contrast of ink laid on paper (linear), both under light (a share of the clean
## stage's, applied to the encoded colour as the pass does).
func _ratio(paper: Color, ink: Color, light: float) -> float:
	var shown: Color = paper.linear_to_srgb()
	var inked: Color = shown.blend(ink)
	var lit_paper: Color = Color(shown.r * light, shown.g * light, shown.b * light)
	var lit_ink: Color = Color(inked.r * light, inked.g * light, inked.b * light)
	var first: float = lit_paper.srgb_to_linear().get_luminance()
	var second: float = lit_ink.srgb_to_linear().get_luminance()
	return (maxf(first, second) + 0.05) / (minf(first, second) + 0.05)


func _floor(problems: PackedStringArray, where: String, ratio: float, least: float) -> void:
	if ratio < least:
		problems.append("%s: %.2f:1 under %.1f:1" % [where, ratio, least])


## A picture's mean colour where it is opaque, in linear light.
func _mean(texture: Texture2D) -> Color:
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	var total: Color = Color(0, 0, 0, 0)
	var count: int = 0
	for y: int in range(0, image.get_height(), 2):
		for x: int in range(0, image.get_width(), 2):
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > 0.9:
				total += pixel.srgb_to_linear()
				count += 1
	return total / float(count)
