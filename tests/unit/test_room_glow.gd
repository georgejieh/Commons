extends GdUnitTestSuite
## The glow behind what the hand or the focus is on (ADR 0044) differs from its ground in
## lightness, not only in hue, so the grayscale walk still shows it: at least 3 to 1 against
## the wall and the shelf at every stage the art has. It is copies of the thing's own shape
## within its reach, never a line, and grows patchier as the village spoils.

## The lightest the wall round the prints and the shelf's cubbyholes get, as relative
## luminance: the 95th percentile of each, measured on the cloud playtest's frames of the
## store at corruption stages 0, 4, 9 and 10 (reports/cloud_room4, 2026-11-29). Stage 0 is
## the lightest of them.
const WALL: float = 0.100
const SHELF: float = 0.139
## The least contrast a large shape needs against its ground (XAG 102).
const LEAST: float = 3.0
## The least the arrival's light on paper differs from the paper in lightness: the desk's
## gold stands at 1.0 to 1.1 there and was not seen (the cloud frames of 2026-12-07).
const LEAST_ON_PAPER: float = 2.0


func after_test() -> void:
	ArtStages.stage_override = -1


func test_the_glow_is_lighter_than_the_wall_and_the_shelf() -> void:
	var glow: float = _luminance(RoomKit.ROOM.glow_color)
	for ground: float in [WALL, SHELF]:
		assert_float((glow + 0.05) / (ground + 0.05)).is_greater_equal(LEAST)


func test_the_light_on_paper_is_darker_than_the_paper() -> void:
	var paper: float = _luminance(ScreenKit.PAPER)
	var amber: float = _luminance(RoomKit.ROOM.glow_paper_color)
	assert_float((paper + 0.05) / (amber + 0.05)).is_greater_equal(LEAST_ON_PAPER)
	var light: TutorialGlow = auto_free(TutorialGlow.new())
	assert_bool(light.color() == RoomKit.ROOM.glow_color).is_true()
	light.on_paper = true
	assert_bool(light.color() == RoomKit.ROOM.glow_paper_color).is_true()


## While the arrival holds the player to its "Got it", only the things held to may glow.
func test_a_hold_lets_only_its_things_glow() -> void:
	var glow: RoomGlow = auto_free(RoomGlow.new())
	glow.thing = auto_free(Button.new())
	var plate: Button = auto_free(Button.new())
	glow.call_out(true)
	assert_bool(glow.lit()).is_true()
	RoomGlow.hold([plate] as Array[Control])
	assert_bool(glow.lit()).is_false()
	RoomGlow.hold([plate, glow.thing] as Array[Control])
	assert_bool(glow.lit()).is_true()
	RoomGlow.hold([])
	assert_bool(glow.lit()).is_true()
	var amber: Color = RoomGlow.on_paper().get_shader_parameter("glow")
	assert_bool(amber.is_equal_approx(RoomKit.ROOM.glow_paper_color)).is_true()


func test_the_glow_is_copies_of_the_shape_within_its_reach() -> void:
	var glow: RoomGlow = auto_free(RoomGlow.new())
	glow.thing = auto_free(Button.new())
	var copies: Array[Vector3] = glow.copies()
	var rings: int = RoomKit.ROOM.glow_rings.size()
	assert_int(copies.size()).is_equal(rings * RoomGlow.DIRECTIONS)
	for copy: Vector3 in copies:
		assert_float(Vector2(copy.x, copy.y).length()).is_less_equal(RoomKit.ROOM.glow_reach + 0.01)
		assert_float(copy.z).is_greater(0.0)
		assert_float(copy.z).is_less_equal(1.0)


func test_the_glow_grows_patchier_with_the_stage() -> void:
	var glow: RoomGlow = auto_free(RoomGlow.new())
	var thing: Button = auto_free(Button.new())
	thing.text = "Buy"
	glow.thing = thing
	ArtStages.stage_override = 0
	var clean: float = _spread(glow.copies())
	ArtStages.stage_override = ArtStages.LAST_STAGE
	var worn: float = _spread(glow.copies())
	assert_float(clean).is_greater(0.0)
	assert_float(worn).is_greater(clean)


func test_an_off_button_does_not_glow() -> void:
	var thing: Button = auto_free(Button.new())
	add_child(thing)
	var glow: RoomGlow = RoomGlow.behind(
		thing, func(_to: RID, _at: Vector2, _s: Color) -> void: pass
	)
	assert_bool(glow.lit()).is_false()
	thing.mouse_entered.emit()
	assert_bool(glow.lit()).is_true()
	thing.disabled = true
	assert_bool(glow.lit()).is_false()
	assert_bool(glow.show_behind_parent).is_true()
	assert_int(glow.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


## The arrival calls the player to a thing with the thing's own glow: it shows with no
## hand on it and reaches further than the hand's glow, in the same shape.
func test_a_called_glow_shows_without_the_hand_and_reaches_further() -> void:
	var thing: Button = auto_free(Button.new())
	add_child(thing)
	var drawn: Array[float] = []
	var glow: RoomGlow = RoomGlow.behind(
		thing, func(_to: RID, at: Vector2, _s: Color) -> void: drawn.append(at.length())
	)
	assert_bool(glow.lit()).is_false()
	glow.call_out(true)
	assert_bool(glow.lit()).is_true()
	assert_bool(glow.is_called()).is_true()
	await await_idle_frame()
	await await_idle_frame()
	var room: StoreRoom = RoomKit.ROOM
	assert_array(drawn).is_not_empty()
	var furthest: float = drawn.max()
	assert_float(furthest).is_greater(room.glow_reach)
	assert_float(furthest).is_less_equal(room.glow_reach * room.glow_call_reach + 0.01)
	glow.call_out(false)
	assert_bool(glow.lit()).is_false()


## How far the first ring's strengths fall below their full strength, at most.
func _spread(copies: Array[Vector3]) -> float:
	var full: float = RoomKit.ROOM.glow_rings[0]
	var most: float = 0.0
	for index: int in RoomGlow.DIRECTIONS:
		most = maxf(most, full - copies[index].z)
	return most


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
