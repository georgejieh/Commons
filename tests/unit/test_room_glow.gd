extends GdUnitTestSuite
## The glow behind what the hand or the focus is on (ADR 0044) differs from its ground in
## lightness, not only in hue, so the grayscale walk still shows it: at least 3 to 1 against
## the wall and the shelf at every stage the art has. It is copies of the thing's own shape
## within its reach, never a line, falls off with no tier, and grows patchier as the village
## spoils. The arrival's light round an outline falls off smoothly, with no band or step.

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


## The arrival's light falls off with no bands or steps (fix 8: its eight rings showed as
## 4 px terraces): rings a pixel wide, each no stronger than the one inside it and at most
## TutorialGlow.STEP_MOST weaker, never stronger than the plates' rings at that distance,
## at the same strength as the eight rings had at their middles, and fading out at the end.
func test_the_arrival_light_falls_off_with_no_steps() -> void:
	var room: StoreRoom = RoomKit.ROOM
	var reach: float = TutorialGlow.reach()
	assert_float(TutorialGlow.BAND).is_less_equal(1.5)
	for old_ring: int in TutorialGlow.PATCHES:
		var middle: float = reach * (old_ring + 0.5) / TutorialGlow.PATCHES
		var at: float = (room.glow_rings.size() - 1) * float(old_ring) / (TutorialGlow.PATCHES - 1)
		var low: int = floori(at)
		var high: int = mini(low + 1, room.glow_rings.size() - 1)
		var was: float = lerpf(room.glow_rings[low], room.glow_rings[high], at - low)
		assert_float(TutorialGlow.falloff(middle)).is_equal_approx(was, 0.001)
	for stage: int in [0, ArtStages.LAST_STAGE]:
		ArtStages.stage_override = stage
		for seeded: int in [TutorialGlow.SEED, TutorialGlow.SEED + 1, 77]:
			var rings: PackedFloat32Array = TutorialGlow.ring_strengths(seeded)
			var said: String = "stage %d seed %d: %s" % [stage, seeded, rings]
			(
				assert_float(rings.size() * TutorialGlow.BAND)
				. override_failure_message(said)
				. is_greater(reach)
			)
			assert_float(rings[rings.size() - 1]).override_failure_message(said).is_less_equal(
				TutorialGlow.STEP_MOST
			)
			for ring: int in rings.size():
				var distance: float = (ring + 0.5) * TutorialGlow.BAND
				if distance <= reach:
					assert_float(rings[ring]).override_failure_message(said).is_less_equal(
						TutorialGlow.falloff(distance) + 0.0001
					)
				if ring == 0:
					continue
				var step: float = rings[ring - 1] - rings[ring]
				assert_float(step).override_failure_message(said).is_greater_equal(0.0)
				assert_float(step).override_failure_message(said).is_less_equal(
					TutorialGlow.STEP_MOST + 0.0001
				)


## The glow falls off with no tier (fix 9: the called glow on Call showed tiers 6 to 8 px
## wide with a hard outer step, and scallops between its eight directions): rings at most
## 1.5 px wide, each tier no stronger than the one inside it and at most
## GlowFalloff.STEP_MOST weaker, the last no more than that above nothing, at the same reach
## and at the strength the old rings showed at their middles, called or not; and enough
## directions that a curve at the called reach scallops no deeper than SCALLOP_MOST.
func test_the_glow_falls_off_with_no_tiers() -> void:
	assert_float(GlowFalloff.BAND).is_less_equal(1.5)
	var far: float = GlowFalloff.reach(true)
	var scallop: float = far * (1.0 - cos(PI / GlowFalloff.DIRECTIONS))
	assert_float(scallop).is_less_equal(GlowFalloff.SCALLOP_MOST)
	for called: bool in [false, true]:
		var tiers: PackedFloat32Array = GlowFalloff.tiers(called)
		var wide: float = GlowFalloff.band(called)
		var said: String = "called %s: %s" % [called, tiers]
		assert_float(wide).override_failure_message(said).is_less_equal(GlowFalloff.BAND)
		assert_float(tiers.size() * wide).is_equal_approx(GlowFalloff.reach(called), 0.01)
		var last: float = tiers[tiers.size() - 1]
		assert_float(last).override_failure_message(said).is_less_equal(GlowFalloff.STEP_MOST)
		for tier: int in range(1, tiers.size()):
			var step: float = tiers[tier - 1] - tiers[tier]
			assert_float(step).override_failure_message(said).is_greater_equal(0.0)
			assert_float(step).override_failure_message(said).is_less_equal(
				GlowFalloff.STEP_MOST + 0.0001
			)
		# At each old tier's middle the glow is as strong as it was, within a step.
		var was: PackedVector2Array = GlowFalloff.was(called)
		for point: int in was.size() - 1:
			var tier: int = mini(floori(was[point].x / wide), tiers.size() - 1)
			assert_float(tiers[tier]).override_failure_message(said).is_equal_approx(
				was[point].y, GlowFalloff.STEP_MOST
			)
	assert_float(GlowFalloff.reach(true)).is_greater(GlowFalloff.reach(false))


func test_the_glow_is_copies_of_the_shape_within_its_reach() -> void:
	var glow: RoomGlow = auto_free(RoomGlow.new())
	glow.thing = auto_free(Button.new())
	var copies: Array[Vector3] = glow.copies()
	var rings: int = GlowFalloff.tiers(false).size()
	assert_int(copies.size() % GlowFalloff.DIRECTIONS).is_equal(0)
	assert_int(copies.size()).is_greater(0)
	assert_int(copies.size()).is_less_equal(rings * GlowFalloff.DIRECTIONS)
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


## How far the first ring's strengths fall below the strongest of them, as a share of it.
func _spread(copies: Array[Vector3]) -> float:
	var strengths: Array[float] = []
	for index: int in GlowFalloff.DIRECTIONS:
		strengths.append(copies[index].z)
	return 1.0 - strengths.min() / strengths.max()


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
