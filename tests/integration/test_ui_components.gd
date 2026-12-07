extends GdUnitTestSuite
## The component theme and interface motion: every button kind has every state, focus
## shows a ring, or on a red ticket the plates' light, and motion settles where it started,
## or skips under reduced motion.

const KINDS: Array[String] = [
	CommonsTheme.PRIMARY, CommonsTheme.SECONDARY, CommonsTheme.COUPON, CommonsTheme.GHOST
]
const STATES: Array[String] = ["normal", "hover", "pressed", "disabled", "focus"]
## The least a light on paper stands against the paper at its strongest, as the arrival's
## light on paper (test_room_glow).
const LEAST_ON_PAPER: float = 2.0


func after_test() -> void:
	Settings.set_value("reduced_motion", SettingsStore.DEFAULTS.get("reduced_motion"))


func test_every_button_kind_has_every_state() -> void:
	var theme: Theme = CommonsTheme.build()
	for kind: String in KINDS:
		for state: String in STATES:
			(
				assert_bool(theme.has_stylebox(state, kind))
				. override_failure_message("%s %s" % [kind, state])
				. is_true()
			)


## A pressed ticket keeps its label where it was, in the middle of the ticket, and tells the
## press by its darker stock and the press's small scale (UiMotion.hoverable): a label that
## sank in a ticket that stayed put read as a button gone off centre (playtest, 2026-11-29).
func test_a_pressed_button_keeps_its_label_in_place() -> void:
	var theme: Theme = CommonsTheme.build()
	for kind: String in KINDS:
		var resting: StyleBoxTexture = theme.get_stylebox("normal", kind)
		for state: String in ["pressed", "hover_pressed", "hover"]:
			var other: StyleBoxTexture = theme.get_stylebox(state, kind)
			for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM] as Array[Side]:
				(
					assert_float(other.get_content_margin(side))
					. override_failure_message("%s %s side %d" % [kind, state, side])
					. is_equal(resting.get_content_margin(side))
				)
		var pressed: StyleBoxTexture = theme.get_stylebox("pressed", kind)
		assert_float(pressed.modulate_color.v).is_less(resting.modulate_color.v)


func test_focus_is_a_visible_ring() -> void:
	var ring: StyleBoxFlat = CommonsTheme.build().get_stylebox("focus", CommonsTheme.SECONDARY)
	assert_bool(ring.draw_center).is_false()
	assert_int(ring.border_width_left).is_greater(0)


## A red ticket's focus is the plates' light, not a ring (fix 9: a flat ring 5 px wide with
## a hard edge, and Declare's light so weak it read as a stain): no border, no centre, a
## falloff to nothing at the glow's reach, and on paper its amber at the ticket's edge stands
## LEAST_ON_PAPER to 1 or more against the paper; on a dark ground it is the desk's gold.
func test_a_red_tickets_focus_is_the_light() -> void:
	var light: StyleBoxFlat = CommonsTheme.build().get_stylebox("focus", CommonsTheme.PRIMARY)
	assert_bool(CommonsTheme.is_light(light)).is_true()
	assert_bool(light.draw_center).is_false()
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM] as Array[Side]:
		assert_int(light.get_border_width(side)).is_equal(0)
		assert_float(light.get_expand_margin(side)).is_equal(0.0)
	assert_int(light.shadow_size).is_equal(roundi(RoomKit.ROOM.glow_reach))
	assert_bool(light.shadow_offset == Vector2.ZERO).is_true()
	var paper: Color = ScreenKit.PAPER
	var edge: Color = paper.lerp(Color(light.shadow_color, 1.0), light.shadow_color.a)
	var contrast: float = (_luminance(paper) + 0.05) / (_luminance(edge) + 0.05)
	assert_float(contrast).is_greater_equal(LEAST_ON_PAPER)
	var dark: StyleBoxFlat = CommonsTheme.focus_light(false)
	assert_bool(dark.shadow_color.is_equal_approx(RoomKit.ROOM.glow_color)).is_true()
	(
		assert_bool(CommonsTheme.is_light(CommonsTheme.build().get_stylebox("focus", "Button")))
		. is_false()
	)


## Every ticket the theme makes is as round as the desk plate in every state, on all four
## corners, and its focus ring is round about the same corner, so no square ring or rule
## stands behind a round face.
func test_every_button_has_the_plate_corner() -> void:
	var theme: Theme = CommonsTheme.build()
	var radius: float = CommonsTheme.STYLE.plate_radius
	for kind: String in KINDS:
		for state: String in STATES + ["hover_pressed"]:
			var box: StyleBox = theme.get_stylebox(state, kind)
			var named: String = "%s %s" % [kind, state]
			if box is StyleBoxFlat:
				var ring: StyleBoxFlat = box
				# A light has no gap round its ticket: it starts at the ticket's own edge.
				var gap: int = 0 if CommonsTheme.is_light(ring) else CommonsTheme.STYLE.focus_gap
				for corner: Corner in (
					[CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]
					as Array[Corner]
				):
					(
						assert_int(ring.get_corner_radius(corner))
						. override_failure_message(named)
						. is_equal(int(radius) + gap)
					)
				continue
			var ticket: StyleBoxTexture = box
			(
				assert_float(ticket.texture_margin_left)
				. override_failure_message(named)
				. is_greater_equal(radius)
			)
			_assert_round_corners(ticket.texture.get_image(), radius, named)


## Each corner of the stock fades out beyond a circle of radius and is solid inside it.
func _assert_round_corners(image: Image, radius: float, named: String) -> void:
	var far: Vector2i = image.get_size() - Vector2i.ONE
	for y: int in int(radius):
		for x: int in int(radius):
			var off: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * radius)
			if absf(off - radius) < 1.0:
				continue
			var outside: bool = off > radius
			for at: Vector2i in [
				Vector2i(x, y), Vector2i(far.x - x, y), Vector2i(x, far.y - y), far - Vector2i(x, y)
			]:
				var alpha: float = image.get_pixelv(at).a
				(
					assert_bool(alpha < 0.5 if outside else alpha > 0.5)
					. override_failure_message("%s corner at %s: alpha %.2f" % [named, at, alpha])
					. is_true()
				)


func test_an_entrance_settles_at_full_size_and_opacity() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	var piece: Control = auto_free(Control.new())
	add_child(piece)
	var pieces: Array[Control] = [piece]
	UiMotion.enter(pieces)
	assert_float(piece.modulate.a).is_less(1.0)
	await TestWait.until(self, _entered.bind([piece] as Array[Control]), "the entrance to settle")
	Settings.set_value("reduced_motion", was)


func test_reduced_motion_skips_entrances_and_stamps() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", true)
	var piece: Control = auto_free(Control.new())
	add_child(piece)
	var pieces: Array[Control] = [piece]
	UiMotion.enter(pieces)
	UiMotion.stamp(piece)
	assert_float(piece.modulate.a).is_equal(1.0)
	assert_vector(piece.scale).is_equal(Vector2.ONE)
	Settings.set_value("reduced_motion", was)


func test_a_count_lands_on_its_value() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	var label: Label = auto_free(Label.new())
	add_child(label)
	UiMotion.count(label, 0.0, 42.0, func(value: float) -> String: return str(roundi(value)))
	await TestWait.until(self, func() -> bool: return label.text == "42", "the count to land on 42")
	Settings.set_value("reduced_motion", was)


## Each helper called again on the same piece ends the tween it made there before, so two
## quick purchases leave one roll and one pulse on the coupon label, not two of each.
func test_a_second_call_ends_the_first_tween() -> void:
	Settings.set_value("reduced_motion", false)
	var shown: Callable = func(value: float) -> String: return str(roundi(value))
	var helpers: Dictionary[String, Callable] = {
		"count": func(label: Label) -> void: UiMotion.count(label, 0.0, 9.0, shown),
		"pulse": func(label: Label) -> void: UiMotion.pulse(label),
		"stamp": func(label: Label) -> void: UiMotion.stamp(label),
		"enter_at": func(label: Label) -> void: UiMotion.enter_at(label, 0.0),
	}
	for helper: String in helpers:
		var label: Label = auto_free(Label.new())
		add_child(label)
		var earlier: Array[Tween] = get_tree().get_processed_tweens()
		helpers[helper].call(label)
		helpers[helper].call(label)
		var running: Array[Tween] = TweenWatch.running_since(get_tree(), earlier)
		assert_int(running.size()).override_failure_message(helper).is_equal(1)
	var coupons: Label = auto_free(Label.new())
	add_child(coupons)
	var purchases: Array[Tween] = get_tree().get_processed_tweens()
	for _purchase: int in 2:
		UiMotion.count(coupons, 9.0, 5.0, shown)
		UiMotion.pulse(coupons)
	assert_int(TweenWatch.running_since(get_tree(), purchases).size()).is_equal(2)


## A page of many pieces closes its gaps up: the last piece waits its turn and is still
## in by enter_within.
func test_a_long_page_is_in_by_enter_within() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	var pieces: Array[Control] = []
	for _piece: int in 30:
		var piece: Control = auto_free(Control.new())
		add_child(piece)
		pieces.append(piece)
	UiMotion.enter(pieces)
	var presets: MotionPresets = UiMotion.PRESETS
	# Timed: the page half an entrance in is the moment looked at.
	await await_millis(int(presets.enter_time * 500.0))
	assert_float(pieces[0].modulate.a).is_greater(0.0)
	assert_float(pieces[29].modulate.a).is_equal(0.0)
	var within: float = presets.enter_within - presets.enter_time * 0.5 + 0.25
	await TestWait.until(self, _entered.bind(pieces), "the whole page to enter", within)
	Settings.set_value("reduced_motion", was)


## A page asks for its pieces' entrances before its Containers have given them a size.
## The pivot follows the size, so a piece settles about its middle and not its corner.
func test_an_entrance_settles_about_the_middle_of_a_piece_sized_later() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	var column: VBoxContainer = auto_free(VBoxContainer.new())
	column.size = Vector2(600, 400)
	var piece: Control = Control.new()
	piece.custom_minimum_size = Vector2(0, 120)
	column.add_child(piece)
	UiMotion.enter_at(piece, 0.0)
	assert_vector(piece.pivot_offset).is_equal(piece.size / 2.0)
	add_child(column)
	await await_idle_frame()
	await await_idle_frame()
	assert_float(piece.size.y).is_equal(120.0)
	assert_float(piece.size.x).is_greater(100.0)
	assert_vector(piece.pivot_offset).is_equal(piece.size / 2.0)
	piece.custom_minimum_size = Vector2(0, 200)
	await await_idle_frame()
	await await_idle_frame()
	assert_float(piece.size.y).is_equal(200.0)
	assert_vector(piece.pivot_offset).is_equal(piece.size / 2.0)
	Settings.set_value("reduced_motion", was)


## Oswald's digits differ in width, so a rolling number keeps room for its widest and
## nothing beside it moves while it rolls. With motion off the room is the same.
func test_a_rolling_number_keeps_one_width() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	var row: HBoxContainer = auto_free(HBoxContainer.new())
	add_child(row)
	var number: Label = ScreenKit.styled("", CommonsTheme.TITLE)
	var beside: Label = ScreenKit.styled("beside", CommonsTheme.TITLE)
	row.add_child(number)
	row.add_child(beside)
	var shown: Callable = func(value: float) -> String: return str(roundi(value))
	# The face does have digits of different widths, or this test proves nothing.
	var spare: float = UiMotion.widest(number, "1") - _plain_width(number, "1")
	assert_float(spare).is_greater(1.0)
	UiMotion.count(number, 111.0, 808.0, shown)
	await await_idle_frame()
	await await_idle_frame()
	var room: float = number.size.x
	var at: float = beside.position.x
	assert_float(room).is_greater_equal(UiMotion.widest(number, "808"))
	for _frame: int in 12:
		await await_idle_frame()
		assert_float(number.size.x).is_equal(room)
		assert_float(beside.position.x).is_equal(at)
	await TestWait.until(self, func() -> bool: return number.text == "808", "the roll to land")
	assert_float(beside.position.x).is_equal(at)
	# A roll down to a shorter number gives the room back when it lands.
	UiMotion.count(number, 808.0, 7.0, shown)
	var gave_back: Callable = func() -> bool:
		return number.custom_minimum_size.x == UiMotion.widest(number, "7")
	await TestWait.until(self, gave_back, "the room to come back as the roll lands")
	assert_str(number.text).is_equal("7")
	Settings.set_value("reduced_motion", true)
	var still: Label = ScreenKit.styled("", CommonsTheme.TITLE)
	row.add_child(still)
	UiMotion.count(still, 111.0, 808.0, shown)
	assert_float(still.custom_minimum_size.x).is_equal(UiMotion.widest(still, "808"))
	Settings.set_value("reduced_motion", was)


func _plain_width(label: Label, text: String) -> float:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## A control that lifts on hover keeps its scale through an entrance, which only fades
## it, and a quiet piece only fades too.
func test_an_entrance_only_fades_a_lifted_button_and_a_quiet_piece() -> void:
	var was: bool = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	var button: Button = auto_free(ScreenKit.button("Go"))
	add_child(button)
	var quiet: Control = auto_free(Control.new())
	add_child(quiet)
	button.grab_focus()
	UiMotion.enter_at(button, 0.0)
	UiMotion.enter_at(quiet, 0.0, true)
	assert_float(button.modulate.a).is_equal(0.0)
	assert_vector(quiet.scale).is_equal(Vector2.ONE)
	assert_float(button.scale.x).is_greater_equal(1.0)
	var lifted: Vector2 = Vector2.ONE * UiMotion.PRESETS.hover_scale
	var entered: Callable = func() -> bool:
		var opaque: bool = button.modulate.a >= 0.99 and quiet.modulate.a >= 0.99
		return opaque and button.scale.is_equal_approx(lifted)
	await TestWait.until(self, entered, "both to enter, the focused button lifted")
	Settings.set_value("reduced_motion", was)


## True once every piece stands at full opacity and its own size.
func _entered(pieces: Array[Control]) -> bool:
	var settled: Callable = func(piece: Control) -> bool:
		return piece.modulate.a >= 0.99 and piece.scale.distance_to(Vector2.ONE) <= 0.01
	return pieces.all(settled)


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
