extends GdUnitTestSuite
## The desk's things move as things (ADR 0046's amendment of 2026-12-05). Each control
## plays its own motion when used and ends at rest; a press during a motion restarts it
## and loses no command; the spectacles, the dish and the booklet hold their motion while
## what they answer stands. A toy answers a touch with a motion and nothing else. Under
## reduced motion nothing tweens and each control shows its end at once.

const SEEDS: Array[int] = [3, 5, 7, 11, 13, 17, 19, 23]
const MOST_STEPS: int = 400

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", false)
	_app = AppKit.make(self)
	_app.new_run(SEEDS[0])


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


## Plays the run on until the player is to lead a trick. False when no seed reaches it.
func _to_lead() -> bool:
	var driver: ControllerScript = ControllerScript.new()
	for seed_value: int in SEEDS:
		_app.new_run(seed_value)
		for _step: int in MOST_STEPS:
			var view: SeatView = _app.controller.table.seat_view()
			var leading: bool = view != null and view.public.current_play == null
			if _app.controller.awaiting() == RunController.AWAIT_PLAY and leading:
				return true
			if not driver.act(_app.controller):
				break
	return false


func _rested(button: PropButton) -> bool:
	return not button.mover.is_running()


## Every toy on the desk, the rack's and the pencil and the paperweight.
func _toys(table: TableScreen) -> Array[DeskToy]:
	var toys: Array[DeskToy] = []
	toys.assign(table.hud.toys.values())
	toys.append_array(table.desk.toys)
	toys.append(table.campaigns.paperweight)
	return toys


## Clicks control's middle, through its turn: the pencil lies turned on its side.
func _click(control: Control) -> void:
	var middle: Vector2 = control.get_global_transform() * (control.size / 2.0)
	var at: Vector2 = control.get_viewport().get_canvas_transform() * middle
	for down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		TestInput.push(self, click)
	await await_idle_frame()


func _assert_rest(kind: ThingMotion.Kind, t: float, rest: bool, named: String) -> void:
	var pose: ThingPose = ThingMotion.pose(kind, t)
	assert_bool(pose.is_rest()).override_failure_message("%s at %.2f" % [named, t]).is_equal(rest)


func test_every_motion_begins_and_ends_at_rest() -> void:
	for kind: ThingMotion.Kind in ThingMotion.Kind.values():
		var named: String = ThingMotion.Kind.find_key(kind)
		if ThingMotion.is_held(kind):
			_assert_rest(kind, 0.0, true, named)
			_assert_rest(kind, 1.0, false, named)
		else:
			_assert_rest(kind, 1.0, true, named)
			# A swing crosses its rest at each half swing, so this point is off any of them.
			_assert_rest(kind, 0.3, false, named)
	# A toy begins where it lies, and its strength never leaves it elsewhere.
	for kind: ThingMotion.Kind in [
		ThingMotion.Kind.ROCK,
		ThingMotion.Kind.SQUEEZE,
		ThingMotion.Kind.RATTLE,
		ThingMotion.Kind.LEAF,
		ThingMotion.Kind.RIFFLE,
		ThingMotion.Kind.TAP,
	]:
		assert_bool(ThingMotion.pose(kind, 0.0).is_rest()).is_true()
		assert_bool(ThingMotion.pose(kind, 1.0, 2.0).is_rest()).is_true()
		var pose: ThingPose = ThingMotion.pose(kind, 0.5, 2.0)
		assert_vector(pose.offset).is_equal(Vector2.ZERO)


func test_each_control_plays_its_motion_and_comes_to_rest() -> void:
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	var cases: Array[Array] = [
		[actions.play, ThingMotion.Kind.STAMP],
		[actions.pass_turn, ThingMotion.Kind.MUG],
		[actions.sort, ThingMotion.Kind.TILE],
		[table.hud.menu, ThingMotion.Kind.KEYS],
	]
	for case: Array in cases:
		var button: PropButton = case[0]
		var rest: Rect2 = button.thing_rect()
		button.play(case[1])
		assert_bool(button.mover.is_running()).override_failure_message(button.text).is_true()
		await TestWait.until(self, _rested.bind(button), "%s to rest" % button.text)
		assert_bool(button.pose().is_rest()).override_failure_message(button.text).is_true()
		# It ends where it began, to the pixel.
		assert_object(button.thing_rect()).override_failure_message(button.text).is_equal(rest)


func test_the_stamp_strikes_with_a_squash_and_flecks_of_ink() -> void:
	var table: TableScreen = await _table()
	var stamp: PropButton = table.actions.play
	stamp.mover.at(ThingMotion.Kind.STAMP, ThingMotion.STRIKE + 0.02)
	assert_float(stamp.pose().squash.x).is_greater(1.0)
	assert_float(stamp.pose().squash.y).is_less(1.0)
	assert_float(stamp.pose().flecks).is_greater_equal(0.0)
	stamp.mover.at(ThingMotion.Kind.STAMP, 1.0)
	assert_bool(stamp.pose().is_rest()).is_true()


func test_a_press_during_a_motion_restarts_it_and_loses_no_command() -> void:
	var table: TableScreen = await _table()
	var sort: PropButton = table.actions.sort
	var hand: HandView = table.hand_view
	var mode: int = hand.sort_mode
	var modes: int = HandView.SORT_KEYS.size()
	sort.pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	var first: float = sort.mover.clock
	assert_float(first).is_greater(0.0)
	sort.pressed.emit()
	assert_float(sort.mover.clock).is_less(first)
	assert_int(hand.sort_mode).is_equal((mode + 2) % modes)
	await TestWait.until(self, _rested.bind(sort), "the tile to rest")
	assert_bool(sort.pose().is_rest()).is_true()


func test_the_spectacles_stay_open_while_the_hint_stands() -> void:
	assert_bool(_to_lead()).is_true()
	var table: TableScreen = await _table()
	var glasses: PropButton = table.actions.hint
	glasses.pressed.emit()
	var open: Callable = func() -> bool: return glasses.mover.clock >= 1.0
	await TestWait.until(self, open, "the spectacles to open")
	assert_bool(glasses.pose().face == ThingPose.Face.OPEN).is_true()
	await await_idle_frame()
	assert_float(glasses.mover.clock).is_equal(1.0)
	# Another choice of cards is not the hint's: they fold and go back.
	_app.hand.clear()
	var shut: Callable = func() -> bool: return glasses.mover.clock <= 0.0
	await TestWait.until(self, shut, "the spectacles to fold")
	assert_bool(glasses.pose().is_rest()).is_true()


func test_the_dish_is_pulled_close_while_the_player_sits_out() -> void:
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	actions.show_sit_out(true)
	actions.show_sitting_out(true)
	var close: Callable = func() -> bool: return actions.sit_out.mover.clock >= 1.0
	await TestWait.until(self, close, "the dish to come close")
	assert_float(actions.sit_out.pose().offset.y).is_greater(0.0)
	actions.show_sitting_out(false)
	var back: Callable = func() -> bool: return actions.sit_out.mover.clock <= 0.0
	await TestWait.until(self, back, "the dish to go back")
	assert_bool(actions.sit_out.pose().is_rest()).is_true()


func test_the_booklet_opens_out_of_the_rules_and_runs_back_into_it() -> void:
	var table: TableScreen = await _table()
	var sheet: CheatSheet = table.cheat_sheet
	var rules: PropButton = table.actions.rules
	sheet.toggle(_app.controller)
	assert_float(sheet.rise.share).is_less(1.0)
	var out: Callable = func() -> bool: return sheet.rise.share >= 1.0
	await TestWait.until(self, out, "the spread to come out")
	assert_bool(rules.mover.is_held()).is_true()
	sheet.shut()
	# On its way back it takes no clicks, and goes once it is in the booklet.
	assert_bool(sheet.visible).is_true()
	assert_int(sheet.mouse_behavior_recursive).is_equal(Control.MOUSE_BEHAVIOR_DISABLED)
	var gone: Callable = func() -> bool: return not sheet.visible
	await TestWait.until(self, gone, "the booklet to close")
	var dropped: Callable = func() -> bool: return rules.mover.clock <= 0.0
	await TestWait.until(self, dropped, "the cover to drop")
	assert_bool(rules.pose().is_rest()).is_true()
	# Opened again, it comes out of the booklet again.
	sheet.toggle(_app.controller)
	assert_float(sheet.rise.share).is_less(1.0)
	sheet.visible = false


func test_a_toy_answers_a_touch_and_does_nothing_else() -> void:
	var table: TableScreen = await _table()
	_app.controller.run_loop().state.inventory.consumables.assign(["mutual_aid"])
	table.campaigns.refresh()
	await await_idle_frame()
	var events: Array[int] = [0]
	_app.controller.event_emitted.connect(func(_event: RunEvent) -> void: events[0] += 1)
	var awaiting: int = _app.controller.awaiting()
	var chosen: Array[int] = _app.hand.selected_ids()
	for toy: DeskToy in _toys(table):
		var thing: Control = toy.target()
		var rest: Transform2D = thing.get_global_transform()
		assert_bool(thing.is_visible_in_tree()).override_failure_message(str(thing)).is_true()
		assert_int(thing.focus_mode).is_equal(Control.FOCUS_NONE)
		await _click(thing)
		var named: String = ThingMotion.Kind.find_key(toy.kind)
		assert_bool(toy.mover.is_running()).override_failure_message(named).is_true()
		var done: Callable = func() -> bool: return not toy.mover.is_running()
		await TestWait.until(self, done, "%s to rest" % named)
		assert_float(thing.rotation).override_failure_message(named).is_equal_approx(
			toy.rest_turn(), 0.0001
		)
		assert_vector(thing.scale).override_failure_message(named).is_equal(Vector2.ONE)
		# It ends where it began, to the pixel.
		var now: Transform2D = thing.get_global_transform()
		assert_bool(now.is_equal_approx(rest)).override_failure_message(named).is_true()
	assert_int(events[0]).is_equal(0)
	assert_int(_app.controller.awaiting()).is_equal(awaiting)
	assert_array(_app.hand.selected_ids()).is_equal(chosen)


func test_under_reduced_motion_nothing_tweens() -> void:
	Settings.set_value("reduced_motion", true)
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	for button: PropButton in [actions.play, actions.pass_turn, actions.sort]:
		button.pressed.emit()
		assert_bool(button.mover.is_running()).is_false()
		assert_bool(button.pose().is_rest()).is_true()
	actions.show_sit_out(true)
	actions.show_sitting_out(true)
	assert_bool(actions.sit_out.mover.is_running()).is_false()
	assert_float(actions.sit_out.mover.clock).is_equal(1.0)
	for toy: DeskToy in _toys(table):
		toy.poke()
		assert_bool(toy.mover.is_running()).is_false()
		assert_vector(toy.target().scale).is_equal(Vector2.ONE)
	var sheet: CheatSheet = table.cheat_sheet
	sheet.toggle(_app.controller)
	assert_float(sheet.rise.share).is_equal(1.0)
	sheet.shut()
	assert_bool(sheet.visible).is_false()


## The furthest a motion turns over the share of its clock from 0 to until, in degrees.
func _widest_turn(kind: ThingMotion.Kind, until: float) -> float:
	var widest: float = 0.0
	for step: int in 101:
		var t: float = until * float(step) / 100.0
		widest = maxf(widest, absf(rad_to_deg(ThingMotion.pose(kind, t).turn)))
	return widest


func test_each_motion_is_big_enough_to_see() -> void:
	# The stamp rises and tilts off its pad, then its blow knocks its label and throws ink.
	var top: ThingPose = ThingMotion.pose(ThingMotion.Kind.STAMP, ThingMotion.STAMP_TOP)
	assert_float(top.offset.y).is_less_equal(-36.0)
	assert_float(absf(rad_to_deg(top.turn))).is_greater_equal(12.0)
	var blow: ThingPose = ThingMotion.pose(ThingMotion.Kind.STAMP, ThingMotion.STRIKE)
	assert_float(blow.jolt).is_equal_approx(4.0, 0.01)
	assert_int(ThingPose.FLECKS).is_greater_equal(5)
	assert_float(ThingPose.FLECK_SIZE).is_greater_equal(3.0)
	assert_float(ThingPose.FLECK_REACH + 30.0 * 0.25).is_less_equal(40.0)
	# The mug lifts 20 px as it tips.
	var lifted: float = 0.0
	for step: int in 101:
		var pose: ThingPose = ThingMotion.pose(ThingMotion.Kind.MUG, float(step) / 100.0)
		if pose.face == ThingPose.Face.OPEN:
			lifted = minf(lifted, pose.offset.y)
	assert_float(lifted).is_less_equal(-20.0)
	# The keys' first swing, and the paperweight's rock.
	assert_float(_widest_turn(ThingMotion.Kind.KEYS, 0.25)).is_greater_equal(14.0)
	assert_float(_widest_turn(ThingMotion.Kind.ROCK, 1.0)).is_greater_equal(6.0)


## The lowest key's tip at the keys' furthest point stands 16 px or more aside of rest.
func test_the_keys_tip_swings_far_enough_to_see() -> void:
	var table: TableScreen = await _table()
	var keys: PropButton = table.hud.menu
	var rest: Rect2 = keys.thing_rect()
	keys.mover.at(ThingMotion.Kind.KEYS, ThingMotion.KEYS_FURTHEST)
	var tip: Vector2 = Vector2(rest.get_center().x, rest.end.y)
	var moved: Vector2 = keys.pose().transform_in(rest) * tip
	assert_float(absf(moved.x - tip.x)).is_greater_equal(16.0)
	keys.mover.at(ThingMotion.Kind.KEYS, 1.0)


## The tile on edge still shows its thickness, and at each end it stands its full height.
func test_the_tile_turns_through_its_edge_and_ends_full_size() -> void:
	var table: TableScreen = await _table()
	var tile: PropButton = table.actions.sort
	var rest: Rect2 = tile.thing_rect()
	tile.mover.at(ThingMotion.Kind.TILE, 0.0)
	assert_object(tile.thing_rect()).is_equal(rest)
	tile.mover.at(ThingMotion.Kind.TILE, 0.5)
	assert_float(tile.thing_rect().size.y).is_greater_equal(8.0)
	tile.mover.at(ThingMotion.Kind.TILE, 1.0)
	assert_object(tile.thing_rect()).is_equal(rest)


## Unfolded, the spectacles spread across and stand centred over their label, rising no
## higher than their open picture (fix 11: they lifted 22 px onto Pass's plate).
func test_the_spectacles_unfold_centred_over_their_label() -> void:
	var table: TableScreen = await _table()
	var glasses: PropButton = table.actions.hint
	var rest: Rect2 = glasses.thing_rect()
	glasses.mover.at(ThingMotion.Kind.SPECTACLES, 1.0)
	var held: Rect2 = glasses.thing_rect()
	glasses.mover.at(ThingMotion.Kind.SPECTACLES, 0.0)
	assert_float(held.get_center().x).is_equal_approx(rest.get_center().x, 0.5)
	assert_float(held.end.y).is_equal_approx(rest.end.y, 0.5)
	assert_float(held.size.x).is_greater(rest.size.x)
