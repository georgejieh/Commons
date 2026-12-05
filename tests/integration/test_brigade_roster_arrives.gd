extends GdUnitTestSuite
## The brigade roster is absent from the table, and takes no room, until its horror begins:
## half of the first name is gone (DreadEffects.roster_begins), which needs a corrupted
## profile (the layer is gated on the corruption stage) and, at the early stages, a hungry
## village too. A sheet whose names all still read never hangs. From then it
## stays for the run. It comes in by the motion kit's quiet fade, or is simply there under
## reduced motion, and a table opened on a run already past it shows it from its first
## frame with no fade. Nothing else on the table moves for it.

const SEED: int = 4301

var _app: App
var _was_size: Vector2i
var _was_reduced: bool


func before_test() -> void:
	_was_size = get_tree().root.size
	_was_reduced = bool(Settings.value("reduced_motion"))
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", _was_reduced)
	ArtStages.stage_override = -1
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _table(level: int, screen: Vector2i) -> TableScreen:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


## The pieces of the right column and the play area, which the roster must never move.
func _layout(table: TableScreen) -> Array[Rect2]:
	var pieces: Array[Rect2] = []
	for piece: Control in [table.seats[Seats.RIGHT], table.debuffs] as Array[Control]:
		pieces.append(piece.get_global_rect())
	# The controls are the prompt's slip and the things (ADR 0046); the rest of their
	# place is open glass.
	pieces.append(table.actions.slip_rect())
	pieces.append(table.actions.things_rect())
	return pieces


func test_the_roster_is_absent_on_a_clean_board_and_comes_when_its_horror_begins() -> void:
	Settings.set_value("reduced_motion", true)
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var where: String = "text %d at %s" % [level, screen]
			ArtStages.stage_override = 0
			var table: TableScreen = await _table(level, screen)
			var dressing: DreadDressing = table.dressing
			table.dread.force(90, 90, false, 0)
			await await_idle_frame()
			assert_bool(dressing.roster().visible).override_failure_message(where).is_false()
			(
				assert_bool(dressing.roster_rect().has_area())
				. override_failure_message(where)
				. is_false()
			)
			var clean: Array[Rect2] = _layout(table)
			table.dread.force(10, 10, false, 4)
			await await_idle_frame()
			(
				assert_bool(bool(dressing.call("roster_begun")))
				. override_failure_message(where)
				. is_true()
			)
			assert_array(_layout(table)).override_failure_message(where).is_equal(clean)
			# With no rule in force the column has the room: it is up, over none of them.
			assert_bool(dressing.roster().visible).override_failure_message(where).is_true()
			for piece: Rect2 in clean:
				(
					assert_bool(dressing.roster_rect().intersects(piece))
					. override_failure_message("%s: roster on %s" % [where, piece])
					. is_false()
				)
			# Once begun it stays, though the board calms.
			table.dread.force(0, 0, false, 0)
			await await_idle_frame()
			(
				assert_bool(bool(dressing.call("roster_begun")))
				. override_failure_message(where)
				. is_true()
			)


func test_an_early_stage_needs_famine_before_the_roster_hangs() -> void:
	Settings.set_value("reduced_motion", true)
	ArtStages.stage_override = 1
	var table: TableScreen = await _table(0, ClipCheck.SIZES[0])
	var dressing: DreadDressing = table.dressing
	# At stage 1 a fed village has scraped a sixth of one name: nothing to notice yet.
	table.dread.force(10, 10, false, 1)
	await await_idle_frame()
	assert_bool(dressing.roster_begun()).is_false()
	assert_bool(dressing.roster().visible).is_false()
	table.dread.force(90, 10, false, 1)
	await await_idle_frame()
	assert_bool(dressing.roster_begun()).is_true()
	assert_bool(dressing.roster().visible).is_true()
	assert_int(dressing.roster().names_left()).is_less(dressing.roster().name_count())


func test_it_fades_in_when_it_begins_in_play_and_is_simply_there_otherwise() -> void:
	Settings.set_value("reduced_motion", false)
	ArtStages.stage_override = 0
	var table: TableScreen = await _table(0, ClipCheck.SIZES[0])
	var dressing: DreadDressing = table.dressing
	assert_bool(bool(dressing.call("roster_begun"))).is_false()
	# The stage rises at a round's start: the board eases toward it as the table plays.
	table.dread.board.set_inputs(10, 10, false, 4)
	var begun: Callable = func() -> bool: return bool(dressing.call("roster_begun"))
	await TestWait.until(self, begun, "the roster's horror to begin")
	assert_bool(dressing.roster().visible).is_true()
	assert_float(dressing.roster().modulate.a).is_less(1.0)
	# A table opened on that run shows it from its first frame, with no fade.
	ArtStages.stage_override = 4
	var again: TableScreen = await _table(0, ClipCheck.SIZES[0])
	assert_bool(bool(again.dressing.call("roster_begun"))).is_true()
	assert_bool(again.dressing.roster().visible).is_true()
	assert_float(again.dressing.roster().modulate.a).is_equal(1.0)
