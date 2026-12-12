extends GdUnitTestSuite
## A meter's bar can be seen to move (fix 22). With the run's meters at a Denunciation of
## 3, 6 and 30 and a Famine of 10, the table's bars hold those values and their fills are
## drawn as long as the value's share of the strip, a pixel at the least, in an ink that
## stands 3:1 or better against the strip's ground in colour and in grayscale, with a tick
## at each band; the strip reaches up under its name and keeps clear of its capitals. A
## change made while the table was away plays when it is back: the bar starts at what the
## table last showed and fills to the run's value after the table's entrance, and a small
## ticket says the signed amount; a fresh table shows the value at once and says nothing;
## under reduced motion the bar is set at once and the ticket stands still for its hold; a
## change at the table says its amount too; a meter the file hides says nothing.

## The values the bars are put at: Famine, Denunciation.
const VALUES: Array[Vector2i] = [Vector2i(0, 3), Vector2i(0, 6), Vector2i(0, 30), Vector2i(10, 0)]
## The least a strip's fill must stand against its ground, in colour and in grayscale.
const SEEN: float = 3.0
## The least room between a gauge's name's capitals and its bar, in pixels.
const NAME_CLEAR: float = 4.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


## Builds the table again, as coming back from the store or the summary does.
func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	return table


## Puts the run's meters at famine and denunciation, as only tests and tools do.
func _put_meters(famine: int, denunciation: int) -> void:
	var state: RunState = _app.controller.run_loop().state
	state.famine = famine
	state.denunciation = denunciation
	_app.controller.reseal_book()


## The strip's ground as it lies on the plate's paper.
static func _ground() -> Color:
	var image: Image = RoomKit.art(RoomParts.LABEL).get_image()
	if image.is_compressed():
		image.decompress()
	var paper: Color = image.get_pixel(image.get_width() >> 1, image.get_height() >> 1)
	var ground: Color = TableDesk.DESK.bar_ground
	return paper.lerp(Color(ground, 1.0), ground.a)


## A colour as the grayscale walk's pass shows it.
static func _gray(color: Color) -> Color:
	var luma: float = color.r * 0.299 + color.g * 0.587 + color.b * 0.114
	return Color(luma, luma, luma)


func test_the_bars_hold_the_runs_meters() -> void:
	for values: Vector2i in VALUES:
		_put_meters(values.x, values.y)
		var hud: TableHud = (await _table()).hud
		var where: String = "Famine %d, Denunciation %d" % [values.x, values.y]
		var shown: Dictionary[MeterStrip, int] = {hud.famine: values.x, hud.denunciation: values.y}
		for bar: MeterStrip in shown:
			var value: int = shown[bar]
			var fill: Rect2 = bar.fill_rect()
			var inside: float = bar.size.x - 2.0 * MeterStrip.RULE
			var said: String = "%s: bar %s, fill %s" % [where, bar.size, fill]
			prints("METER", said)
			assert_float(bar.value).override_failure_message(said).is_equal(float(value))
			var long: float = roundf(inside * value / bar.max_value)
			if value > 0:
				long = maxf(long, 1.0)
			assert_float(fill.size.x).override_failure_message(said).is_equal(long)
			assert_float(fill.size.y).override_failure_message(said).is_equal(
				bar.size.y - 2.0 * MeterStrip.RULE
			)


func test_the_fill_shows_against_its_ground_with_a_tick_at_each_band() -> void:
	var hud: TableHud = (await _table()).hud
	var ground: Color = _ground()
	var bands: Array[MeterBands] = [RunDefaults.METERS.famine, RunDefaults.METERS.denunciation]
	var bars: Array[MeterStrip] = [hud.famine, hud.denunciation]
	for index: int in bars.size():
		var bar: MeterStrip = bars[index]
		var ink: Color = bar.fill_ink()
		var seen: float = Contrast.ratio(ink, ground)
		var gray: float = Contrast.ratio(_gray(ink), _gray(ground))
		var said: String = "ink %s on %s: %.2f, in grayscale %.2f" % [ink, ground, seen, gray]
		prints("METER", said)
		assert_float(seen).override_failure_message(said).is_greater_equal(SEEN)
		assert_float(gray).override_failure_message(said).is_greater_equal(SEEN)
		var ticks: PackedFloat32Array = bar.ticks()
		var marks: Array[int] = bands[index].marks()
		assert_int(ticks.size()).is_equal(3)
		var inside: float = bar.size.x - 2.0 * MeterStrip.RULE
		for mark: int in marks.size():
			var share: float = (ticks[mark] - MeterStrip.RULE) / inside
			assert_float(share).is_equal_approx(marks[mark] / bar.max_value, 1.0 / inside)


## The strip reaches meter_rise up into the room under its name, its holder as tall as a
## meter's plate, and keeps NAME_CLEAR from the name's capitals at every text size.
func test_the_strip_stands_clear_of_its_name() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var hud: TableHud = (await _table()).hud
		for bar: MeterStrip in [hud.famine, hud.denunciation]:
			var title: Label = bar.get_parent().get_child(0) as Label
			var font: Font = title.get_theme_font("font")
			var baseline: float = (
				title.global_position.y + font.get_ascent(title.get_theme_font_size("font_size"))
			)
			var holder: Control = bar.get_parent().get_parent() as Control
			var said: String = (
				"text %d: bar %s, baseline %.1f, holder %s"
				% [level, bar.get_global_rect(), baseline, holder.get_global_rect()]
			)
			(
				assert_float(bar.global_position.y - baseline)
				. override_failure_message(said)
				. is_greater_equal(NAME_CLEAR)
			)
			assert_float(holder.size.y).override_failure_message(said).is_equal_approx(
				RackGauge.meter_tall(), 0.5
			)


func test_a_change_made_away_fills_when_the_table_is_back() -> void:
	await _table()
	_put_meters(0, 3)
	Settings.set_value("reduced_motion", false)
	var hud: TableHud = (await _table()).hud
	var bar: MeterStrip = hud.denunciation
	assert_float(bar.value).is_equal(0.0)
	assert_float(hud.goal(RunCorrections.DENUNCIATION)).is_equal(3.0)
	assert_bool(hud.ticket(RunCorrections.DENUNCIATION).visible).is_false()
	var ticket: MeterTicket = hud.ticket(RunCorrections.DENUNCIATION)
	await TestWait.until(self, func() -> bool: return ticket.visible, "the ticket")
	assert_str(ticket.words()).is_equal("+3")
	await TestWait.until(self, func() -> bool: return is_equal_approx(bar.value, 3.0), "the fill")
	assert_bool(hud.ticket(RunCorrections.FAMINE).visible).is_false()
	await TestWait.until(self, func() -> bool: return not ticket.visible, "the ticket to go")


func test_a_fresh_table_shows_the_meters_at_once_and_says_nothing() -> void:
	_put_meters(10, 30)
	Settings.set_value("reduced_motion", false)
	var hud: TableHud = (await _table()).hud
	assert_float(hud.famine.value).is_equal(10.0)
	assert_float(hud.denunciation.value).is_equal(30.0)
	for _frame: int in 3:
		await await_idle_frame()
	assert_bool(hud.ticket(RunCorrections.FAMINE).visible).is_false()
	assert_bool(hud.ticket(RunCorrections.DENUNCIATION).visible).is_false()


func test_under_reduced_motion_the_bar_is_set_and_the_ticket_stands() -> void:
	await _table()
	_put_meters(10, 0)
	var hud: TableHud = (await _table()).hud
	var ticket: MeterTicket = hud.ticket(RunCorrections.FAMINE)
	assert_float(hud.famine.value).is_equal(10.0)
	assert_bool(ticket.visible).is_true()
	assert_str(ticket.words()).is_equal("+10")
	var at: Vector2 = ticket.global_position
	for _frame: int in 5:
		await await_idle_frame()
	assert_vector(ticket.global_position).is_equal(at)
	assert_float(ticket.modulate.a).is_equal(1.0)
	await TestWait.until(self, func() -> bool: return not ticket.visible, "the ticket to go")


func test_a_change_at_the_table_says_its_amount() -> void:
	var hud: TableHud = (await _table()).hud
	hud.nudge_meter(RunCorrections.DENUNCIATION, 3.0)
	var ticket: MeterTicket = hud.ticket(RunCorrections.DENUNCIATION)
	assert_str(ticket.words()).is_equal("+3")
	assert_bool(ticket.visible).is_true()
	hud.nudge_meter(RunCorrections.DENUNCIATION, -2.0)
	assert_str(ticket.words()).is_equal(tr("meter.fall").format({"amount": 2}))
	var holder: Rect2 = ArtSilhouette.on_screen(hud.denunciation.get_parent().get_parent())
	var drawn: Rect2 = ticket.get_global_rect()
	assert_float(drawn.position.x).is_greater_equal(holder.position.x)
	assert_float(drawn.end.x).is_less_equal(holder.end.x)
	# Hung from the holder's foot, so the meter's name and the bar's fill are never covered.
	var bar: MeterStrip = hud.denunciation
	assert_float(drawn.position.y).is_greater_equal(bar.get_global_rect().end.y)
	assert_float(drawn.position.y).is_equal_approx(holder.end.y - MeterTicket.PINNED, 1.0)
	# Under where the fill will end, not where it stood when the move began.
	var ends: Rect2 = (
		bar.get_global_transform() * bar.fill_rect_at(hud.goal(RunCorrections.DENUNCIATION))
	)
	var middle: float = drawn.get_center().x
	var kept: float = clampf(
		ends.end.x, holder.position.x + drawn.size.x / 2.0, holder.end.x - drawn.size.x / 2.0
	)
	assert_float(middle).is_equal_approx(kept, 1.0)


## The ticket stands as long as the presets say when it is said, read as the game runs, so
## the walk that slows it for its frames is heard.
func test_the_ticket_stands_as_long_as_the_presets_say_then() -> void:
	var hud: TableHud = (await _table()).hud
	var presets: MotionPresets = UiMotion.PRESETS
	var was: float = presets.score_label_time
	presets.score_label_time = was * 4.0
	hud.nudge_meter(RunCorrections.DENUNCIATION, 3.0)
	presets.score_label_time = was
	var ticket: MeterTicket = hud.ticket(RunCorrections.DENUNCIATION)
	# Timed: the ticket must still stand past the time the presets gave before the change.
	await get_tree().create_timer(was * 2.0).timeout
	assert_bool(ticket.visible).is_true()
	await TestWait.until(self, func() -> bool: return not ticket.visible, "the ticket to go")


func test_a_meter_the_file_hides_says_nothing() -> void:
	await _table()
	_put_meters(10, 0)
	_app.controller.run_loop().state.books.dark.assign([RunCorrections.FAMINE])
	_app.controller.reseal_book()
	var hud: TableHud = (await _table()).hud
	assert_bool(hud.shows_meter(RunCorrections.FAMINE)).is_false()
	assert_bool(hud.ticket(RunCorrections.FAMINE).visible).is_false()
	hud.nudge_meter(RunCorrections.FAMINE, 3.0)
	assert_bool(hud.ticket(RunCorrections.FAMINE).visible).is_false()
