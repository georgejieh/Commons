extends GdUnitTestSuite
## The wear of the title's type (ADR 0045): the line under the name and the boards' words
## are never clean and worsen with the corruption stage (WornInk), a little of their ink
## dropped out and their edge rougher at stage 0, more at each stage. The wear stays
## under what reading asks: a drop-out is narrower than a stroke and keeps some of its ink,
## the edge moves a pixel at the most, and nothing in it moves in time.

const PAGE: TitlePage = TitlePoster.PAGE
## The most of the type's ink that may ever drop out, and the least of its ink a drop-out
## keeps.
const DROPPED_MOST: float = 0.15
const KEPT_LEAST: float = 0.25
## The widest a drop-out may be, in pixels of a 1920-wide page: under the 4 px of the
## thinnest stroke the page sets at Standard, so no stroke is cut through.
const HOLE_MOST: float = 3.0
## The furthest an edge may be shoved, in the type's own pixels.
const ROUGH_MOST: float = 1.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	get_tree().root.size = ClipCheck.SIZES[0]
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	ArtStages.stage_override = -1
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(stage: int) -> TitleScreen:
	ArtStages.stage_override = stage
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


func _worn(thing: CanvasItem) -> ShaderMaterial:
	assert_object(thing.material).is_instanceof(ShaderMaterial)
	var made: ShaderMaterial = thing.material
	assert_object(made.shader).is_same(WornInk.SHADER)
	return made


## The line and every board are drawn in worn ink. All of the line wears; of a board only
## what is drawn in ink, darker than its wood at rest, lit or pressed, so the plank is
## left as it is painted.
func test_the_line_and_the_boards_words_are_drawn_in_worn_ink() -> void:
	var title: TitleScreen = await _show(0)
	var line: ShaderMaterial = _worn(title.line())
	assert_float(line.get_shader_parameter("only_under")).is_greater(1.0)
	assert_int(title.boards().size()).is_greater_equal(5)
	for board: SignBoard in title.boards():
		var words: ShaderMaterial = _worn(board)
		var under: float = words.get_shader_parameter("only_under")
		assert_float(under).is_equal(WornInk.INK_UNDER)
		var ink: Color = board.get_theme_color("font_color")
		assert_float(maxf(ink.r, maxf(ink.g, ink.b)) * SignBoard.LIT).is_less(under)
		var wood: Color = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
		assert_float(maxf(wood.r, maxf(wood.g, wood.b))).is_greater(under * 2.0)
		# The glow behind the board keeps its own light.
		assert_object(board.glow().material).is_not_same(words)


## Nothing is clean, and everything worsens: at stage 0 a little ink has dropped out and
## the edge is a little rough, and at each later painting more, up to what the page's
## data says for the last stage.
func test_the_wear_is_there_at_stage_0_and_grows_with_the_stage() -> void:
	var dropped: Array[float] = []
	var rough: Array[float] = []
	for stage: int in [0, 4, 9]:
		var title: TitleScreen = await _show(stage)
		var line: ShaderMaterial = _worn(title.line())
		var words: ShaderMaterial = _worn(title.boards()[0])
		for amount: String in ["drop", "rough", "thin", "cell"]:
			assert_float(words.get_shader_parameter(amount)).is_equal(
				line.get_shader_parameter(amount)
			)
		dropped.append(_share_under(line.get_shader_parameter("drop")))
		rough.append(line.get_shader_parameter("rough"))
	var said: String = "ink dropped %s, edge shoved %s" % [dropped, rough]
	assert_float(dropped[0]).override_failure_message(said).is_equal_approx(PAGE.type_drop.x, 0.005)
	assert_float(dropped[2]).override_failure_message(said).is_equal_approx(PAGE.type_drop.y, 0.005)
	assert_float(rough[0]).override_failure_message(said).is_equal_approx(PAGE.type_rough.x, 0.001)
	assert_float(rough[2]).override_failure_message(said).is_equal_approx(PAGE.type_rough.y, 0.001)
	assert_float(dropped[0]).override_failure_message(said).is_greater(0.01)
	assert_float(rough[0]).override_failure_message(said).is_greater(0.1)
	for later: int in [1, 2]:
		assert_float(dropped[later]).override_failure_message(said).is_greater(
			dropped[later - 1] + 0.02
		)
		assert_float(rough[later]).override_failure_message(said).is_greater(rough[later - 1] + 0.1)


## At its worst the wear leaves every word to be read: little of the ink is gone, a
## drop-out keeps some of its ink and is narrower than a stroke, so no stroke that tells
## one letter from another is lost, and an edge moves a pixel at the most.
func test_the_worst_wear_leaves_every_stroke() -> void:
	var title: TitleScreen = await _show(9)
	var worn: ShaderMaterial = _worn(title.line())
	var level: float = worn.get_shader_parameter("drop")
	var cell: float = worn.get_shader_parameter("cell")
	assert_float(_share_under(level)).is_less_equal(DROPPED_MOST)
	assert_float(worn.get_shader_parameter("thin")).is_greater_equal(KEPT_LEAST)
	assert_float(worn.get_shader_parameter("rough")).is_less_equal(ROUGH_MOST)
	var tile: Image = WornInk.grain().get_image()
	var widest: int = 0
	for flip: bool in [false, true]:
		for row: int in WornInk.SIZE:
			var run: int = 0
			# Twice round the tile, since it repeats: a drop-out may cross its edge.
			for pace: int in WornInk.SIZE * 2:
				var along: int = pace % WornInk.SIZE
				var here: Color = tile.get_pixel(row, along) if flip else tile.get_pixel(along, row)
				run = run + 1 if here.r < level else 0
				widest = maxi(widest, mini(run, WornInk.SIZE))
	var said: String = "the widest drop-out is %d grains of %.1f px" % [widest, cell]
	assert_float(widest * cell).override_failure_message(said).is_less_equal(HOLE_MOST)


## The wear lies still: the grain is one seeded tile, the same every time it is made, the
## shader reads no clock, and with motion reduced or not the type is drawn the same.
func test_the_wear_lies_still() -> void:
	assert_bool(WornInk.SHADER.code.contains("TIME")).is_false()
	var tile: Image = WornInk.grain().get_image()
	assert_vector(Vector2(tile.get_size())).is_equal(Vector2(WornInk.SIZE, WornInk.SIZE))
	var again: Image = WornInk.noise().get_seamless_image(WornInk.SIZE, WornInk.SIZE)
	for at: Vector2i in [Vector2i(0, 0), Vector2i(17, 201), Vector2i(255, 255)]:
		assert_float(tile.get_pixelv(at).r).is_equal_approx(again.get_pixelv(at).r, 0.005)
	var still: TitleScreen = await _show(4)
	var reduced: Dictionary[String, float] = _amounts(_worn(still.line()))
	Settings.set_value("reduced_motion", false)
	var moving: TitleScreen = await _show(4)
	assert_dict(_amounts(_worn(moving.line()))).is_equal(reduced)


func _amounts(worn: ShaderMaterial) -> Dictionary[String, float]:
	var made: Dictionary[String, float] = {}
	for amount: String in ["drop", "rough", "thin", "cell", "only_under"]:
		made[amount] = worn.get_shader_parameter(amount)
	return made


## The share of the grain that lies under a level: the share of ink a drop at it takes.
func _share_under(level: float) -> float:
	var tile: Image = WornInk.grain().get_image()
	var under: int = 0
	for x: int in WornInk.SIZE:
		for y: int in WornInk.SIZE:
			under += 1 if tile.get_pixel(x, y).r < level else 0
	return float(under) / (WornInk.SIZE * WornInk.SIZE)
