extends GdUnitTestSuite
## A household's marks on its seat card (ADR 0048): each mark and each pair shows for its
## state and not otherwise; none reaches the name, the cards left, the placard, the fan
## and its eye or the speech slip, and all stay on the card's paint, clear of the turn's
## glow round it, at every text size in both windows with the widest name, the placard
## on and both marks; the hunger stamp lies on the card's paper at its top right, off the
## photograph, 6 px or more from the name's ink and clear of the count's words, the fan
## and the role row; each reads by its shape and words in grayscale; reduced motion shows
## a mark with no stamping; the split's events stamp and lift them; and the Set summary,
## the Set's sheet and the dossier say the same in words.

const SEED: int = 7731
const HUNGERS: Array[VillagerStates.Hunger] = [
	VillagerStates.Hunger.NONE, VillagerStates.Hunger.HUNGRY, VillagerStates.Hunger.STARVING
]
const WATCHES: Array[VillagerStates.Watch] = [
	VillagerStates.Watch.NONE, VillagerStates.Watch.WATCHED, VillagerStates.Watch.MARKED
]
## Each band's mark by its tooltip's key.
const HUNGER_KEYS: Array[String] = ["", "seat.mark.hungry", "seat.mark.starving"]
const WATCH_KEYS: Array[String] = ["", "seat.mark.watched", "seat.mark.marked"]
## The least room, by paint, between a watch mark and the fan, the placard, the role's and
## the count's words.
const WATCH_CLEAR: float = 8.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED, true)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _frames(count: int) -> void:
	for _frame: int in count:
		await await_idle_frame()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await _frames(3)
	table.skip_events()
	assert_int(table.seats.size()).is_equal(2)
	return table


func test_each_mark_and_each_pair_shows_for_its_state_only() -> void:
	var table: TableScreen = await _table()
	for seat: int in table.seats:
		var marks: HouseholdMarks = table.seats[seat].marks
		for hunger: int in HUNGERS.size():
			for watch: int in WATCHES.size():
				marks.show_marks(HUNGERS[hunger], WATCHES[watch], false)
				var expected: Array[String] = []
				for key: String in [HUNGER_KEYS[hunger], WATCH_KEYS[watch]]:
					if not key.is_empty():
						expected.append(tr(key))
				var shown: Array = marks.shown().keys()
				(
					assert_array(shown)
					. override_failure_message("seat %d hunger %d watch %d" % [seat, hunger, watch])
					. contains_exactly_in_any_order(expected)
				)


## The fullest card: the widest name, the placard on, the widest count and words on the
## scrap, the dread's eye on the fan, and a mark of each kind.
func test_no_mark_reaches_what_the_card_must_show() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = await _table()
			TableWorstCase.fill(_app, table, {})
			for seat: int in table.seats:
				var panel: SeatPanel = table.seats[seat]
				var widest: String = TableWorstCase.widest(
					panel.name_label, RunPeople.every_surname()
				)
				panel.setup(seat, widest)
			# The placard on, then the role line's words in its place.
			for landlord: bool in [true, false]:
				for seat: int in table.seats:
					table.seats[seat].set_role(landlord, not landlord)
				for pair: Array in [[2, 2], [1, 1], [2, 1], [1, 2]]:
					for seat: int in table.seats:
						table.seats[seat].marks.show_marks(pair[0], pair[1], false)
					await _frames(3)
					for seat: int in table.seats:
						var where: String = (
							"size %d %s seat %d landlord %s marks %s"
							% [level, screen, seat, landlord, pair]
						)
						_check_clear(table.seats[seat], where)


func _check_clear(panel: SeatPanel, where: String) -> void:
	var box: RoomBox = RoomBox.new(
		RoomParts.CARD, RoomShadow.Kind.STANDS, TableDesk.DESK.card_inset
	)
	# The card is drawn scaled to its column: its paint on screen is scaled with it.
	var paint: Rect2 = (
		panel.card.get_global_transform() * box.painted_rect(Rect2(Vector2.ZERO, panel.card.size))
	)
	var keep: Dictionary[String, Rect2] = {
		"name": WordBox.of(panel.name_label),
		"count": WordBox.of(panel.count),
		"fan": panel.fan.get_global_rect(),
		"placard": panel.placard.get_global_rect(),
		"speech": panel.speech_line.get_global_rect(),
	}
	var shown: Dictionary[String, Rect2] = panel.marks.shown()
	assert_int(shown.size()).override_failure_message(where).is_equal(2)
	_check_ration(panel, where)
	for mark: String in shown:
		var rect: Rect2 = shown[mark]
		(
			assert_bool(paint.encloses(rect))
			. override_failure_message(
				"%s: %s %s off the card's paint %s" % [where, mark, rect, paint]
			)
			. is_true()
		)
		for piece: String in keep:
			(
				assert_bool(rect.intersects(keep[piece]))
				. override_failure_message(
					"%s: %s %s over the %s %s" % [where, mark, rect, piece, keep[piece]]
				)
				. is_false()
			)
	_check_watch(panel, where)


## The watch marks, the slip and the reeducation band, 8 px or more by paint from the fan's
## backs as drawn, the placard, the role line's words and the count's words.
func _check_watch(panel: SeatPanel, where: String) -> void:
	var keep: Dictionary[String, Rect2] = {
		"fan": panel.fan.get_global_transform() * panel.fan.painted(),
		"count": WordBox.of(panel.count),
	}
	if panel.placard.modulate.a > 0.5:
		keep["placard"] = panel.placard.get_global_rect()
	else:
		keep["role"] = WordBox.of(panel.role)
	var checked: int = 0
	for watch: Control in [panel.marks.slip, panel.marks.stamp]:
		if not watch.is_visible_in_tree():
			continue
		checked += 1
		var rect: Rect2 = watch.get_global_rect()
		for piece: String in keep:
			var clear: Rect2 = keep[piece].grow(WATCH_CLEAR)
			(
				assert_bool(keep[piece].has_area() and rect.intersects(clear))
				. override_failure_message(
					(
						"%s: %s %s within %d px of the %s %s"
						% [where, watch.tooltip_text, rect, WATCH_CLEAR, piece, keep[piece]]
					)
				)
				. is_false()
			)
	assert_int(checked).override_failure_message(where).is_equal(1)


## The hunger stamp on the card's paper at its top right, beside the name: off the
## photograph and its clip, 6 px or more from the name's ink, clear of the count's words,
## the fan and the role row, and clear of the watch marks.
func _check_ration(panel: SeatPanel, where: String) -> void:
	var marks: HouseholdMarks = panel.marks
	var portrait: ClipPortrait = marks.get_parent()
	var to_screen: Transform2D = portrait.get_global_transform()
	var ration: Rect2 = marks.ration.get_global_rect()
	var named: Rect2 = WordBox.of(panel.name_label)
	var keep: Dictionary[String, Rect2] = {
		"photograph": to_screen * portrait.picture_rect(),
		"clip": to_screen * portrait.clip_rect(),
		"name's ink and 6 px": named.grow(6.0),
		"count": WordBox.of(panel.count),
		"fan": panel.fan.get_global_rect(),
		"role row": panel.role.get_global_rect(),
		"placard": panel.placard.get_global_rect(),
	}
	for piece: String in keep:
		(
			assert_bool(ration.intersects(keep[piece]))
			. override_failure_message(
				"%s: hunger stamp %s on the %s %s" % [where, ration, piece, keep[piece]]
			)
			. is_false()
		)
	# Beside the name: level with it, right of it.
	(
		assert_bool(ration.position.x > named.end.x and ration.position.y < named.end.y)
		. override_failure_message("%s: hunger stamp %s not beside %s" % [where, ration, named])
		. is_true()
	)
	for watch: Control in [marks.slip, marks.stamp]:
		var box: Rect2 = watch.get_global_rect()
		var on: bool = watch.visible and ration.intersects(box)
		(
			assert_bool(on)
			. override_failure_message(
				"%s: hunger stamp %s on %s %s" % [where, ration, watch.tooltip_text, box]
			)
			. is_false()
		)


## Grayscale keeps each mark: its ink stands off its paper by luminance, the two watch marks
## carry words, and the hunger stamp carries one word when hungry, open, and another when
## starving, in a solid band.
func test_the_marks_read_without_colour() -> void:
	var paper: Color = CampaignPaper.paper(BowlGrime.wear())
	assert_float(Contrast.ratio(OfficeStamp.inked(ScreenKit.INK), ScreenKit.OLD_PAPER)).is_greater(
		4.5
	)
	assert_float(Contrast.ratio(OfficeStamp.inked(ScreenKit.INK), paper)).is_greater(4.5)
	assert_float(Contrast.ratio(OfficeStamp.inked(ScreenKit.SEAL), ScreenKit.PAPER)).is_greater(4.5)
	assert_str(tr("seat.mark.word.watched")).is_not_equal("seat.mark.word.watched")
	for key: String in [
		"seat.mark.word.marked", "seat.mark.word.hungry", "seat.mark.word.starving"
	]:
		assert_str(tr(key)).is_not_equal(key)
	assert_str(tr("seat.mark.word.hungry")).is_not_equal(tr("seat.mark.word.starving"))
	var table: TableScreen = await _table()
	var marks: HouseholdMarks = table.seats[Seats.RIGHT].marks
	var watched: Vector2 = marks.slip.size
	var marked: Vector2 = marks.stamp.size
	var starving: String = tr("seat.mark.word.starving").to_upper()
	var band: Vector2 = OfficeStamp.band_size(
		starving, TableDesk.DESK.mark_type, HouseholdMarks.RATION_PAD
	)
	# The hunger stamp has room for the starving word's band; the slip lies flat and long;
	# the stamp is turned across the corner.
	assert_float(marks.ration.size.x).is_greater_equal(band.x)
	assert_float(marks.ration.size.y).is_greater_equal(band.y)
	assert_float(watched.x / watched.y).is_greater(3.0)
	assert_float(marked.y).is_greater(watched.y)


func test_reduced_motion_shows_a_mark_with_no_stamping() -> void:
	var table: TableScreen = await _table()
	var marks: HouseholdMarks = table.seats[Seats.LEFT].marks
	Settings.set_value("reduced_motion", true)
	marks.show_marks(VillagerStates.Hunger.HUNGRY, VillagerStates.Watch.MARKED, true)
	for mark: Control in [marks.ration, marks.stamp]:
		assert_bool(mark.visible).is_true()
		assert_float(mark.modulate.a).is_equal(1.0)
		assert_vector(mark.scale).is_equal(Vector2.ONE)
		assert_float(mark.rotation).is_equal(0.0)
	marks.show_marks(VillagerStates.Hunger.NONE, VillagerStates.Watch.NONE, true)
	assert_bool(marks.ration.visible).is_false()
	assert_bool(marks.stamp.visible).is_false()
	Settings.set_value("reduced_motion", false)
	marks.show_marks(VillagerStates.Hunger.HUNGRY, VillagerStates.Watch.NONE, true)
	assert_vector(marks.ration.scale).is_not_equal(Vector2.ONE)


## The split's events stamp a household's marks on and lift them, as the table plays them;
## the run's state is set as the events leave it, as the table reads it once they drain.
func test_the_splits_events_stamp_and_lift_the_marks() -> void:
	var table: TableScreen = await _table()
	var state: RunState = _app.controller.run_loop().state
	var family_id: String = state.table[Seats.RIGHT]
	var marks: HouseholdMarks = table.seats[Seats.RIGHT].marks
	var meters: MeterTable = RunDefaults.METERS
	state.villager_hunger[family_id] = meters.villager_hungry
	state.villager_denunciation[family_id] = meters.villager_watched
	var hungry: int = meters.villager_hungry
	var watched: int = meters.villager_watched
	table.player.push(
		RunEvent.new(RunEvent.Type.VILLAGER_HUNGER, Seats.RIGHT, 15, hungry, family_id)
	)
	table.player.push(
		RunEvent.new(RunEvent.Type.VILLAGER_DENOUNCED, Seats.RIGHT, 25, watched, family_id)
	)
	table.player.flush()
	assert_int(marks.shown_hunger()).is_equal(VillagerStates.Hunger.HUNGRY)
	assert_int(marks.shown_watch()).is_equal(VillagerStates.Watch.WATCHED)
	state.villager_hunger[family_id] = hungry - 10
	table.player.push(
		RunEvent.new(RunEvent.Type.VILLAGER_HUNGER, Seats.RIGHT, -10, hungry - 10, family_id)
	)
	table.player.flush()
	assert_int(marks.shown_hunger()).is_equal(VillagerStates.Hunger.NONE)
	assert_int(marks.shown_watch()).is_equal(VillagerStates.Watch.WATCHED)


## A household that sits down hungry and watched carries its marks from the start; the
## player's own seat has none to carry.
func test_a_household_sits_down_with_its_marks() -> void:
	var state: RunState = _app.controller.run_loop().state
	state.villager_hunger[state.table[Seats.LEFT]] = RunDefaults.METERS.villager_starving
	state.villager_denunciation[state.table[Seats.LEFT]] = RunDefaults.METERS.villager_marked
	var table: TableScreen = await _table()
	var marks: HouseholdMarks = table.seats[Seats.LEFT].marks
	assert_int(marks.shown_hunger()).is_equal(VillagerStates.Hunger.STARVING)
	assert_int(marks.shown_watch()).is_equal(VillagerStates.Watch.MARKED)
	assert_bool(table.seats.has(Seats.PLAYER)).is_false()
	assert_int(table.seats[Seats.RIGHT].marks.shown().size()).is_equal(0)


## The dossier says in words what the card carries, the Set's sheet names a household back
## from reeducation, and the Set summary names one sent there.
func test_the_dossier_the_sheet_and_the_summary_say_it_in_words() -> void:
	var loop: RunLoop = _app.controller.run_loop()
	var state: RunState = loop.state
	var family_id: String = state.table[Seats.RIGHT]
	state.villager_hunger[family_id] = RunDefaults.METERS.villager_hungry
	state.villager_denunciation[family_id] = RunDefaults.METERS.villager_marked
	var dossier: DossierScreen = _app.show_screen(ScreenId.DOSSIER, true)
	var lines: Array = Array(dossier.entries(Seats.RIGHT))
	assert_array(lines).contains([tr("seat.mark.hungry"), tr("seat.mark.marked")])
	assert_array(Array(dossier.entries(Seats.LEFT))).not_contains([tr("seat.mark.hungry")])
	var script: ControllerScript = ControllerScript.new()
	while script.act(_app.controller):
		pass
	assert_int(_app.controller.awaiting()).is_equal(RunController.AWAIT_SET_OVER)
	assert_int(Roster.entry(state, family_id).status).is_equal(RosterEntry.Status.REEDUCATION)
	var summary: SetSummaryScreen = _app.show_screen(ScreenId.SET_SUMMARY, true)
	var surname: String = tr(_app.controller.seats.family_name_key(family_id))
	var line: String = tr("summary.reeducated").format({"name": surname})
	assert_array(Array(summary.fate_lines())).contains([line])
	assert_str(line).is_equal("The %s household was sent for reeducation." % surname)
	var back: String = tr("intro.returned").format({"name": surname})
	assert_str(back).is_equal("The %s household is back from reeducation." % surname)
	var returned: bool = false
	for _set: int in RunDefaults.VILLAGE.reeducation_sets + 1:
		assert_int(RunScript.next_set(loop)).is_equal(RunLoop.Reason.OK)
		if SetIntroScreen.returned_lines(_app.controller).has(back):
			returned = true
			break
		while script.act(_app.controller):
			pass
	assert_bool(returned).is_true()
