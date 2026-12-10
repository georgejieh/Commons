extends GdUnitTestSuite
## The desk's controls say what they do (ADR 0046): the Sort tile's face is the sort in
## force, through presses and a table built again; a control whose command is refused never
## glows, not even with the focus; a refused command's words still read on their label; the
## prompt's slip keeps even room over and under its words (its sides by ink: test_prompt_slip);
## no thing comes within 8 px of a plate not its own.

## The label's paper as it renders under the lamp at stage 0 (cloud frame
## 48_table_focus_play, playtest/table-2).
const PLATE: Color = Color8(232, 192, 127)
## The worst case's run (test_table_worst_case), whose bidding the player can take.
const WORST_SEED: int = 4301
## The least room between a thing's paint and a plate not its own, in pixels.
const CLEAR: float = 8.0

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


## The tile's face, its letters and its label for the sort in force.
func _shows(table: TableScreen) -> String:
	var actions: ActionBar = table.actions
	var face: Texture2D = actions.sort.rest_face()
	var banded: bool = face == RoomKit.art(RoomParts.TILE_TURNED)
	var mode: HandView.Sort = table.hand_view.sort_mode
	var letters: String = "pips" if banded else TileInk.face_letters(mode)
	return "%s %s" % [letters, actions.sort.text]


func _expected(mode: HandView.Sort) -> String:
	var letters: String = "pips"
	match mode:
		HandView.Sort.RANK:
			letters = tr("sort.tile.rank")
		HandView.Sort.GROUPS:
			letters = tr("sort.tile.groups")
	var named: String = tr("action.sort_by").format({"mode": tr(HandView.SORT_KEYS[mode])})
	return "%s %s" % [letters, named]


func test_the_tile_keeps_its_face_under_the_hand() -> void:
	var table: TableScreen = await _table()
	var sort: PropButton = table.actions.sort
	sort.pressed.emit()
	assert_int(table.hand_view.sort_mode).is_equal(HandView.Sort.SUIT)
	await TestWait.until(self, func() -> bool: return sort.pose().is_rest(), "the tile to rest")
	# The focus opens a thing; a tile has no open picture, so it shows the side it turned to.
	sort.grab_focus()
	await TestWait.until(self, func() -> bool: return sort.openness() >= 1.0, "the tile lit")
	assert_object(sort.drawn_face()).is_same(RoomKit.art(RoomParts.TILE_TURNED))


func test_the_sort_tile_shows_the_sort_in_force() -> void:
	var table: TableScreen = await _table()
	assert_str(_shows(table)).is_equal(_expected(HandView.Sort.RANK))
	for _press: int in 3:
		table.actions.sort.pressed.emit()
		await await_idle_frame()
		assert_str(_shows(table)).is_equal(_expected(table.hand_view.sort_mode))
	# Built again, as at a new text size, the table keeps the sort and its face.
	table.actions.sort.pressed.emit()
	var kept: HandView.Sort = table.hand_view.sort_mode
	assert_int(kept).is_equal(HandView.Sort.SUIT)
	var built: TableScreen = await _table()
	built.keep_sort(kept)
	await await_idle_frame()
	assert_str(_shows(built)).is_equal(_expected(HandView.Sort.SUIT))
	# Resumed, the table opens sorted by rank, and its tile says so.
	_app.resume_to_screen()
	await await_idle_frame()
	await await_idle_frame()
	var resumed: TableScreen = _app.switcher.current() as TableScreen
	assert_object(resumed).is_not_null()
	assert_str(_shows(resumed)).is_equal(_expected(resumed.hand_view.sort_mode))


## A control that is off never glows, for the focus or the hand (fix 9: a refused Play kept
## the focus and glowed beside the arrival's light on Pass).
func test_a_refused_control_never_glows() -> void:
	var table: TableScreen = await _table()
	var play: PropButton = table.actions.play
	table.hand_view.get_viewport().gui_release_focus()
	_app.hand.clear()
	await await_idle_frame()
	assert_bool(play.disabled).is_true()
	play.grab_focus()
	await await_idle_frame()
	assert_bool(play.glow().lit()).is_false()
	play.mouse_entered.emit()
	await await_idle_frame()
	assert_bool(play.glow().lit()).is_false()
	play.mouse_exited.emit()


func test_a_refused_word_reads_on_its_label() -> void:
	var table: TableScreen = await _table()
	for button: PropButton in [table.actions.play, table.actions.pass_turn, table.actions.sort]:
		var inked: Color = button.get_theme_color("font_color")
		var refused: Color = button.get_theme_color("font_disabled_color")
		var ready_ratio: float = _contrast(PLATE.blend(inked), PLATE)
		var refused_ratio: float = _contrast(PLATE.blend(refused), PLATE)
		assert_float(refused_ratio).override_failure_message(button.text).is_greater_equal(4.5)
		assert_float(refused_ratio).is_less_equal(ready_ratio * 0.6)


static func _contrast(one: Color, other: Color) -> float:
	var first: float = one.srgb_to_linear().get_luminance()
	var second: float = other.srgb_to_linear().get_luminance()
	var lighter: float = maxf(first, second)
	var darker: float = minf(first, second)
	return (lighter + 0.05) / (darker + 0.05)


func test_the_prompts_slip_keeps_even_room_round_its_words() -> void:
	var lines: Array[String] = [
		"Pass.",
		"Wang holds the landlord seat.",
		"Wang holds the landlord seat. Grabbing it adds 3 Resentment.",
	]
	for level: int in [0, TextSize.count() - 1]:
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		var actions: ActionBar = table.actions
		for line: String in lines:
			actions.say(line)
			await await_idle_frame()
			var where: String = "size %d, %s" % [level, line]
			var slip: Rect2 = actions.slip_rect()
			var reading: Label = actions.reading
			var box: Rect2 = reading.get_global_rect()
			var font: Font = reading.get_theme_font("font")
			var px: int = reading.get_theme_font_size("font_size")
			var edge: Vector4 = TableDesk.DESK.prompt_edge
			var caps: float = box.position.y + WordBox.cap_drop(font, px) - slip.position.y
			assert_float(caps - edge.y).override_failure_message(where).is_equal_approx(12.0, 1.0)
			var count: int = reading.get_line_count()
			var spacing: float = reading.get_theme_constant("line_spacing")
			var words: float = count * font.get_height(px) + (count - 1) * spacing
			var baseline: float = box.position.y + words - font.get_descent(px)
			var under: float = slip.end.y - edge.w - baseline
			assert_float(under).override_failure_message(where).is_equal_approx(12.0, 1.0)
			# Its sides by ink against the paint beside the lines: test_prompt_slip.
			assert_bool(count >= 1 and count <= 3).override_failure_message(where).is_true()


## At the largest text, with the longest prompt, three rules in force and either seat the
## landlord, the prompt's slip and the rules slip are whole and on screen, and neither
## lies on the other, on the right seat or on the hand's last card.
func test_the_prompt_and_the_rules_slip_keep_clear_at_the_largest_text() -> void:
	var was: Vector2i = get_tree().root.size
	_app.new_run(WORST_SEED)
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	for screen: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen
		var table: TableScreen = await TableWorstCase.open(_app, self)
		for landlord: int in [Seats.LEFT, Seats.RIGHT]:
			TableWorstCase.fill(_app, table, {})
			for seat: int in table.seats:
				table.seats[seat].set_role(seat == landlord, false)
			table.actions.say(tr("table.must_play"))
			for _frame: int in 4:
				await await_idle_frame()
			var where: String = "%s, landlord %d" % [screen, landlord]
			_check_slips(table, where)
	get_tree().root.size = was
	Settings.set_value(TextSize.SETTING, 0)


func _check_slips(table: TableScreen, where: String) -> void:
	var screen: Rect2 = get_tree().root.get_visible_rect()
	var prompt: Rect2 = table.actions.slip_rect()
	var rules: Rect2 = table.debuffs.get_global_rect()
	assert_bool(table.debuffs.visible).override_failure_message(where).is_true()
	(
		assert_int(table.actions.reading.get_line_count())
		. override_failure_message(where)
		. is_less_equal(3)
	)
	var last: CardView = null
	for child: Node in table.hand_view.get_children():
		if child is CardView and (child as Control).visible:
			last = child as CardView
	var card: Rect2 = TableWorstCase.drawn(last)
	var seat: Rect2 = table.seats[Seats.RIGHT].get_global_rect()
	for named: String in ["prompt", "rules"]:
		var slip: Rect2 = prompt if named == "prompt" else rules
		var seen: String = "%s: %s slip %s" % [where, named, slip]
		assert_bool(screen.encloses(slip)).override_failure_message(seen + " off screen").is_true()
		var on_card: bool = slip.intersects(card)
		assert_bool(on_card).override_failure_message("%s on card %s" % [seen, card]).is_false()
		var on_seat: bool = slip.intersects(seat)
		assert_bool(on_seat).override_failure_message("%s on seat %s" % [seen, seat]).is_false()
	var meet: String = "%s: prompt %s on rules %s" % [where, prompt, rules]
	assert_bool(prompt.intersects(rules)).override_failure_message(meet).is_false()


## At each text size on both windows, playing and bidding, no thing's paint comes within
## CLEAR of a plate not its own: at rest, opened under the hand, or at any point of its
## motion (fix 11: the opened spectacles lay on Pass's plate, the opening booklet 1 px
## from Hint's).
func test_no_thing_comes_near_another_plate() -> void:
	Settings.set_value(HintSetting.SETTING, true)
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var actions: ActionBar = (await _table()).actions
			for bidding: bool in [false, true]:
				actions.show_bidding(bidding)
				await await_idle_frame()
				var where: String = "size %d %s bidding %s" % [level, screen, bidding]
				var motions: Dictionary[PropButton, ThingMotion.Kind] = _motions(actions)
				for thing: PropButton in _things(actions):
					if motions.has(thing):
						for step: int in 11:
							thing.mover.at(motions[thing], step / 10.0)
							problems.append_array(_near(actions, thing, "%s, %d" % [where, step]))
						thing.mover.at(motions[thing], 0.0)
					# A refused control does not open under the hand.
					thing.grab_focus()
					if thing.shows_open():
						await TestWait.until(
							self, func() -> bool: return thing.openness() >= 1.0, "open"
						)
					problems.append_array(_near(actions, thing, where + ", open"))
					thing.release_focus()
	Settings.set_value(TextSize.SETTING, 0)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## Each control's motion, as the table plays it.
func _motions(actions: ActionBar) -> Dictionary[PropButton, ThingMotion.Kind]:
	return {
		actions.play: ThingMotion.Kind.STAMP,
		actions.call_landlord: ThingMotion.Kind.STAMP,
		actions.play_on: ThingMotion.Kind.STAMP,
		actions.pass_turn: ThingMotion.Kind.MUG,
		actions.decline: ThingMotion.Kind.MUG,
		actions.sit_out: ThingMotion.Kind.DISH,
		actions.hint: ThingMotion.Kind.SPECTACLES,
		actions.sort: ThingMotion.Kind.TILE,
		actions.rules: ThingMotion.Kind.BOOKLET,
	}


## The things shown among the controls.
func _things(actions: ActionBar) -> Array[PropButton]:
	var shown: Array[PropButton] = []
	for thing: PropButton in [
		actions.play,
		actions.pass_turn,
		actions.sit_out,
		actions.hint,
		actions.sort,
		actions.rules,
		actions.call_landlord,
		actions.decline,
		actions.play_on
	]:
		if thing.is_visible_in_tree():
			shown.append(thing)
	return shown


## Where thing's paint comes within CLEAR of a plate shown that is not its own.
func _near(actions: ActionBar, thing: PropButton, where: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var box: Rect2 = thing.thing_rect()
	var face: Texture2D = thing.drawn_face()
	var used: Rect2 = ArtSilhouette.used(face)
	var scale: Vector2 = box.size / face.get_size()
	var drawn: Rect2 = Rect2(box.position + used.position * scale, used.size * scale)
	var paint: Rect2 = thing.get_global_transform() * drawn
	for other: PropButton in _things(actions):
		var plate: Rect2 = other.get_global_transform() * other.plate_rect()
		if other != thing and paint.grow(CLEAR).intersects(plate):
			found.append(
				(
					"%s: %s %s within %.0f of %s's plate %s"
					% [where, thing.text, paint, CLEAR, other.text, plate]
				)
			)
	return found
