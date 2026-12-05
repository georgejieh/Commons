extends GdUnitTestSuite
## The table as the brigade office's desk under glass (ADR 0046). What the office tells
## the player lies under the glass and draws below it; what is in play lies on it. The
## poster covers the glass with its sun and the peasant's face inside it at both shapes,
## and the dressing keeps its place on the poster. Each control is a thing that shows its
## other picture on hover and on focus and rests after; Play, Pass and Sort answer on the
## press. The landlord's card alone wears the placard, the fan shows the count, and the
## Rules booklet turns by mouse, keys and pad.

const SEED: int = 3
const SEEDS: Array[int] = [3, 5, 7, 11, 13, 17, 19, 23]
const MOST_STEPS: int = 400

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


## Plays the run on until the player is to play, following a play they may pass on
## (follow true) or leading (false). False when no seed reaches it.
func _to_turn(follow: bool) -> bool:
	var driver: ControllerScript = ControllerScript.new()
	for seed_value: int in SEEDS:
		_app.new_run(seed_value)
		for _step: int in MOST_STEPS:
			var view: SeatView = _app.controller.table.seat_view()
			var following: bool = view != null and view.public.current_play != null
			if _app.controller.awaiting() == RunController.AWAIT_PLAY and following == follow:
				if not follow or _app.controller.table.pass_refusal().is_empty():
					return true
			if not driver.act(_app.controller):
				break
	return false


## The player's own round events of type kind, as the run sends them.
func _watch(kind: RoundEvent.Type) -> Array[RoundEvent]:
	var seen: Array[RoundEvent] = []
	var watch: Callable = func(event: RunEvent) -> void:
		var round_event: RoundEvent = event.round_event
		if round_event != null and round_event.type == kind and round_event.seat == Seats.PLAYER:
			seen.append(round_event)
	_app.controller.event_emitted.connect(watch)
	return seen


## Presses the mouse's button down on control and does not let go.
func _press_down(control: Control) -> void:
	await TestInput.point_at(self, control)
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = _on_screen(control)
	down.global_position = down.position
	TestInput.push(self, down)


## The middle of control in the viewport's own pixels.
func _on_screen(control: Control) -> Vector2:
	return control.get_viewport().get_canvas_transform() * control.get_global_rect().get_center()


func _release(control: Control) -> void:
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = _on_screen(control)
	up.global_position = up.position
	TestInput.push(self, up)
	await await_idle_frame()


func test_what_the_office_tells_you_lies_under_the_glass_and_the_play_on_it() -> void:
	var table: TableScreen = await _table()
	var glass: int = table.desk.glass.get_index()
	assert_object(table.desk.glass.get_parent()).is_same(table)
	_assert_rect(table.desk.glass.get_global_rect(), TableDesk.DESK.glass)
	for under: Control in [table.desk.poster, table.dressing, table.desk.you_strip]:
		assert_int(under.get_index()).override_failure_message(under.name).is_less(glass)
	for on: Control in [
		table.hand_view,
		table.pile,
		table.board,
		table.ledger.get_parent(),
		table.actions,
		table.hud,
		table.seats[Seats.RIGHT],
		table.seats[Seats.LEFT],
		table.debuffs
	]:
		var held: Node = on
		while held.get_parent() != table:
			held = held.get_parent()
		assert_int(held.get_index()).override_failure_message(on.name).is_greater(glass)
	# The line that says what the player is lies on its strip, under the glass.
	assert_bool(table.desk.you_strip.is_ancestor_of(table.you)).is_true()


func _assert_rect(rect: Rect2, expected: Rect2) -> void:
	assert_vector(rect.position).is_equal_approx(expected.position, Vector2.ONE)
	assert_vector(rect.size).is_equal_approx(expected.size, Vector2.ONE)


func test_the_posters_sun_and_face_lie_inside_the_glass_at_both_shapes() -> void:
	var desk: DeskTop = TableDesk.DESK
	for screen: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen
		var table: TableScreen = await _table()
		var poster: DeskPoster = table.desk.poster
		assert_bool(poster.clip_contents).is_true()
		_assert_rect(poster.get_global_rect(), desk.glass)
		# The poster covers the whole glass.
		assert_bool(poster.surface.get_global_rect().encloses(desk.glass)).is_true()
		var inside: Rect2 = desk.glass.grow(-desk.poster_keep)
		for point: Vector2 in [desk.poster_sun, desk.poster_face]:
			var at: Vector2 = poster.on_poster(point)
			(
				assert_bool(inside.has_point(at))
				. override_failure_message("%s at %s on %s" % [point, at, screen])
				. is_true()
			)


func test_the_dressing_keeps_its_place_on_the_poster() -> void:
	for screen: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen
		var table: TableScreen = await _table()
		var poster: DeskPoster = table.desk.poster
		var chairs: int = 0
		for piece: String in ["empty_chairs", "extra_chair"]:
			for chair: Node in table.dressing.pieces[piece].get_children():
				var spot: Vector2 = chair.get_meta(DreadDressing.SPOT_META)
				var at: Vector2 = (chair as Control).global_position
				assert_vector(at).is_equal_approx(poster.on_poster(spot), Vector2.ONE)
				chairs += 1
		assert_int(chairs).is_greater(0)
		# The stages swap the poster's own texture, so what they draw moves with it.
		assert_object(table.surface).is_same(poster.surface)


func test_each_control_shows_its_other_picture_on_hover_and_focus_and_rests_after() -> void:
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	actions.show_bidding(false)
	await await_idle_frame()
	var things: Array[PropButton] = [
		actions.play, actions.pass_turn, actions.hint, actions.rules, table.hud.menu
	]
	for thing: PropButton in things:
		thing.disabled = false
		var named: String = thing.text
		assert_bool(thing.shows_open()).override_failure_message(named).is_false()
		thing.mouse_entered.emit()
		assert_float(thing.openness()).override_failure_message(named).is_equal(1.0)
		assert_bool(thing.glow().lit()).override_failure_message(named).is_true()
		thing.mouse_exited.emit()
		assert_float(thing.openness()).override_failure_message(named).is_equal(0.0)
		thing.grab_focus()
		assert_float(thing.openness()).override_failure_message(named).is_equal(1.0)
		assert_bool(thing.glow().lit()).override_failure_message(named).is_true()
		thing.release_focus()
		assert_float(thing.openness()).override_failure_message(named).is_equal(0.0)
		assert_bool(thing.glow().lit()).override_failure_message(named).is_false()


func test_a_refused_control_keeps_its_label_fades_its_words_and_stays_shut() -> void:
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	actions.show_bidding(false)
	for thing: PropButton in [actions.play, actions.pass_turn, actions.hint]:
		thing.disabled = false
		await await_idle_frame()
		var plate: Rect2 = thing.plate_rect()
		var ink: Color = thing.get_theme_color("font_color")
		thing.disabled = true
		await await_idle_frame()
		# The same paper, the same size; only the words fade.
		assert_bool(thing.shows_spent()).override_failure_message(thing.text).is_false()
		assert_object(thing.plate_rect()).override_failure_message(thing.text).is_equal(plate)
		var faded: Color = thing.get_theme_color("font_disabled_color")
		assert_float(faded.a).is_equal_approx(ink.a * ActionBar.REFUSED_INK, 0.01)
		thing.mouse_entered.emit()
		assert_float(thing.openness()).override_failure_message(thing.text).is_equal(0.0)
		assert_bool(thing.glow().lit()).override_failure_message(thing.text).is_false()
		thing.mouse_exited.emit()
		thing.disabled = false
		await await_idle_frame()


func test_play_and_pass_and_sort_answer_on_the_press_within_a_tenth_of_a_second() -> void:
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	for thing: PropButton in [actions.play, actions.pass_turn, actions.sort]:
		assert_int(thing.action_mode).override_failure_message(thing.text).is_equal(
			BaseButton.ACTION_MODE_BUTTON_PRESS
		)
		assert_float(thing.open_time).override_failure_message(thing.text).is_less_equal(0.1)
	assert_float(TableDesk.DESK.press_time).is_less_equal(0.1)


func test_pass_is_sent_while_the_mug_is_still_held_down() -> void:
	assert_bool(_to_turn(true)).override_failure_message("no turn to pass on").is_true()
	var table: TableScreen = await _table()
	var passed: Array[RoundEvent] = _watch(RoundEvent.Type.PASSED)
	var mug: PropButton = table.actions.pass_turn
	assert_bool(mug.disabled).is_false()
	await _press_down(mug)
	# Sent on the press, before the button is let go; the mug is set down meanwhile.
	assert_int(passed.size()).is_equal(1)
	assert_bool(mug.shows_open()).is_false()
	await _release(mug)
	assert_int(passed.size()).is_equal(1)


func test_play_is_sent_while_the_stamp_is_still_held_down() -> void:
	assert_bool(_to_turn(false)).override_failure_message("no turn to lead").is_true()
	var table: TableScreen = await _table()
	var played: Array[RoundEvent] = _watch(RoundEvent.Type.PLAYED)
	_app.hand.select_only(ControllerScript.new().choose_play(_app.controller))
	await await_idle_frame()
	var stamp: PropButton = table.actions.play
	assert_bool(stamp.disabled).is_false()
	await _press_down(stamp)
	assert_int(played.size()).is_equal(1)
	await _release(stamp)


func test_the_landlord_alone_wears_the_placard_and_it_comes_down_when_the_seat_is_open() -> void:
	var driver: ControllerScript = ControllerScript.new()
	var found: bool = false
	for seed_value: int in SEEDS:
		_app.new_run(seed_value)
		driver.play_to(self, _app.controller, RunController.AWAIT_PLAY)
		if _app.controller.run.landlord_seat() != Seats.PLAYER:
			found = true
			break
	assert_bool(found).override_failure_message("no villager took the seat").is_true()
	var table: TableScreen = await _table()
	var landlord: int = _app.controller.run.landlord_seat()
	for seat: int in table.seats:
		var placard: SeatPlacard = table.seats[seat].placard
		var wears: bool = placard.modulate.a > 0.5 and placard.is_visible_in_tree()
		assert_bool(wears).override_failure_message("seat %d" % seat).is_equal(seat == landlord)
	# It lies in the role line's place, its top 6 px under the count's baseline, lettered
	# in the game's type, clear of the portrait, and the role line steps aside while it is on.
	await await_idle_frame()
	var worn: SeatPanel = table.seats[landlord]
	var board: Rect2 = worn.placard.get_global_rect()
	assert_str(worn.banner.text).is_equal(tr("table.landlord").to_upper())
	assert_bool(worn.card.get_global_rect().encloses(board)).is_true()
	assert_bool(worn.portrait_rect().intersects(board)).is_false()
	var font: Font = worn.count.get_theme_font("font")
	var baseline: float = worn.count.get_global_position().y
	baseline += font.get_ascent(worn.count.get_theme_font_size("font_size"))
	var under: float = TableDesk.DESK.placard_under_count
	assert_float(board.position.y - baseline).is_equal_approx(under, 1.0)
	assert_float(worn.role.modulate.a).is_equal(0.0)
	worn.set_open()
	assert_float(worn.placard.modulate.a).is_equal(0.0)


func test_the_fan_shows_the_count_up_to_what_fits() -> void:
	var table: TableScreen = await _table()
	var seat: SeatPanel = table.seats[Seats.LEFT]
	for cards: int in [1, 2, 5, 17, 20]:
		seat.set_count(cards)
		await await_idle_frame()
		var shown: int = seat.fan.shown()
		var most: int = mini(cards, TableDesk.DESK.fan_most)
		assert_int(shown).override_failure_message("%d cards" % cards).is_between(1, most)
		# Each back fan_step from the next, so each shows its edge.
		var step: float = TableDesk.DESK.fan_step * (shown - 1)
		assert_float(seat.fan.front.position.x).is_equal_approx(step, 0.01)
		assert_str(seat.count.text).is_equal(SeatPanel.count_text(cards))
		# The fan never runs off the card.
		var card: Rect2 = seat.card.get_global_rect()
		assert_bool(card.encloses(seat.fan.get_global_rect())).is_true()
	seat.set_count(5)
	assert_int(seat.fan.shown()).is_equal(5)
	seat.set_count(17)
	assert_int(seat.fan.shown()).is_equal(TableDesk.DESK.fan_most)
	seat.set_count(0)
	assert_int(seat.fan.shown()).is_equal(0)


func test_the_rules_booklet_turns_by_keys_pad_and_mouse() -> void:
	var table: TableScreen = await _table()
	var booklet: CheatSheet = table.cheat_sheet
	booklet.toggle(_app.controller)
	await await_idle_frame()
	await await_idle_frame()
	assert_int(booklet.spreads()).is_greater_equal(CheatSheet.PARTS.size())
	assert_int(booklet.shown()).is_equal(0)
	await TestInput.tap_key(self, KEY_RIGHT)
	assert_int(booklet.shown()).is_equal(1)
	await TestInput.tap_pad(self, JOY_BUTTON_RIGHT_SHOULDER)
	assert_int(booklet.shown()).is_equal(2)
	await TestInput.tap_key(self, KEY_PAGEUP)
	assert_int(booklet.shown()).is_equal(1)
	await TestInput.tap_pad(self, JOY_BUTTON_LEFT_SHOULDER)
	assert_int(booklet.shown()).is_equal(0)
	# The turned-up corners at the pages' feet.
	booklet.corners()[1].pressed.emit()
	await await_idle_frame()
	assert_int(booklet.shown()).is_equal(1)
	booklet.corners()[0].pressed.emit()
	await await_idle_frame()
	assert_int(booklet.shown()).is_equal(0)
	# Its tabs open each part.
	TestInput.press(self, booklet, tr("rules.round.title"))
	await await_idle_frame()
	assert_int(booklet.shown()).is_greater(0)
	# The arrows turn the pages, never the hand's cursor, while it is open.
	assert_bool(booklet.visible).is_true()


func test_the_booklet_holds_the_old_sheets_lines_and_how_a_round_goes() -> void:
	var table: TableScreen = await _table()
	var booklet: CheatSheet = table.cheat_sheet
	booklet.toggle(_app.controller)
	await await_idle_frame()
	var printed: PackedStringArray = []
	for spread: int in booklet.spreads():
		booklet.turn_to(spread)
		await await_idle_frame()
		for page: Control in booklet.pages():
			for label: Label in page.find_children("*", "Label", true, false):
				printed.append(label.text)
	var text: String = "\n".join(printed)
	for type: Pattern.Type in ReadingText.hand_types():
		var key: String = ReadingText.type_key(type)
		assert_str(text).contains(tr("pattern." + key))
		assert_str(text).contains(tr("cheat.example." + key))
		assert_str(text).contains(booklet.rate_text(type))
	assert_str(text).contains(booklet.rank_order_text())
	for key: String in RulesPages.ROUND + RulesPages.RANKS:
		if key != "rules.round.chains":
			assert_str(text).contains(tr(key))
	assert_str(text).contains(tr("cheat.keywords"))
	assert_str(text).contains(tr("cheat.active"))
