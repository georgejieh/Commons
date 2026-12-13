extends GdUnitTestSuite
## The round's result stays on its banner until the player dismisses it: no time takes it
## down; a click, the confirm key or a pad's A dismisses it once, and only after the banner
## is in and has shown for its minimum time; that input reaches nothing under it; the queue
## holds the round's last events until then and plays them after; and the line under it
## names the confirm key as bound.

const SEED: int = 4242

var _was_events: Array[InputEvent] = []


func before_test() -> void:
	_was_events = InputMap.action_get_events(ResultBanner.CONFIRM)


func after_test() -> void:
	InputMap.action_erase_events(ResultBanner.CONFIRM)
	for event: InputEvent in _was_events:
		InputMap.action_add_event(ResultBanner.CONFIRM, event)
	Settings.set_value("reduced_motion", SettingsStore.DEFAULTS.get("reduced_motion"))
	Saves.run_service().delete()
	Saves.profile_service().delete()


## The table's moments over a full-window button, with the queue that plays to them.
func _stage() -> Array[Node]:
	var under: Button = auto_free(Button.new())
	var moments: TableMoments = auto_free(TableMoments.new())
	var ledger: Ledger = auto_free(Ledger.new())
	var pile: TrickPile = auto_free(TrickPile.new())
	var motion: TableMotion = auto_free(TableMotion.new())
	var player: EventPlayer = auto_free(EventPlayer.new())
	for node: Node in [under, moments, ledger, pile, motion, player]:
		add_child(node)
	under.size = get_viewport().get_visible_rect().size
	moments.size = Vector2(1920, 1080)
	var names: Dictionary[int, String] = {0: "You", 1: "Wang", 2: "Zhao"}
	var seats: Dictionary[int, SeatPanel] = {}
	moments.setup(ledger, pile, motion, player, seats, names, {})
	ledger.setup(names)
	# As the table does: events a skip plays at once play silently.
	player.played.connect(func(event: RunEvent) -> void: moments.on_event(event, player.flushing))
	return [moments, player, under]


## Plays a round's end through the queue: Wang the landlord wins and takes 228 in rent,
## and the next deal waits behind it.
func _end_round(player: EventPlayer) -> void:
	player.push(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_STARTED, 1)))
	player.push(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_ENDED, 1)))
	player.push(RunEvent.new(RunEvent.Type.STAKES_PAID, 1, 1, 228.0))
	player.push(RunEvent.new(RunEvent.Type.DEALT))


func _waiting(moments: TableMoments) -> Callable:
	return func() -> bool: return moments.callout.is_waiting()


func _can_go(moments: TableMoments) -> Callable:
	return func() -> bool: return moments.result.can_let_go()


## No time takes the result down: past the banner's whole show and hold and the round's
## hold, it still shows and the round's last events wait behind it.
func test_the_result_stands_until_the_player_lets_it_go() -> void:
	Settings.set_value("reduced_motion", false)
	var staged: Array[Node] = _stage()
	var moments: TableMoments = staged[0]
	var player: EventPlayer = staged[1]
	_end_round(player)
	await TestWait.until(self, _waiting(moments), "the result to stand")
	var takeover_seconds: float = Callout.seconds_for(Callout.Tier.TAKEOVER)
	# Timed: the subject is that no time takes the result down, so time passes.
	await get_tree().create_timer(takeover_seconds + UiMotion.PRESETS.round_end_hold + 0.5).timeout
	assert_bool(moments.callout.is_waiting()).is_true()
	assert_bool(player.is_idle()).is_false()
	assert_int(player.next_event().type).is_equal(RunEvent.Type.STAKES_PAID)
	assert_str(moments.callout.shown_sub()).is_equal(
		tr("banner.rent").format({"amount": Strings.score(228.0), "name": "Zhao"})
	)
	assert_str(moments.result.hint()).contains(ResultBanner.confirm_key())


## A click, the confirm key and a pad's A each dismiss the result once, only after its
## minimum time; the dismissing input presses nothing under it, and the queue plays on.
func test_each_input_lets_it_go_once_and_only_after_its_least_time() -> void:
	Settings.set_value("reduced_motion", false)
	for input: String in ["click", "key", "pad"]:
		var staged: Array[Node] = _stage()
		var moments: TableMoments = staged[0]
		var player: EventPlayer = staged[1]
		var under: Button = staged[2]
		var gone: Array[int] = [0]
		moments.result.let_go.connect(func() -> void: gone[0] += 1)
		var pressed: Array[int] = [0]
		under.pressed.connect(func() -> void: pressed[0] += 1)
		_end_round(player)
		await TestWait.until(self, _waiting(moments), "the result to stand")
		# Too soon: the banner is still coming in.
		await _give(input)
		assert_bool(moments.callout.is_waiting()).override_failure_message(input).is_true()
		await TestWait.until(self, _can_go(moments), "the result to be ready to go")
		await _give(input)
		assert_int(gone[0]).override_failure_message(input).is_equal(1)
		assert_bool(moments.callout.is_waiting()).override_failure_message(input).is_false()
		var idle: Callable = func() -> bool: return player.is_idle()
		await TestWait.until(self, idle, "the queue to play on after " + input)
		assert_int(pressed[0]).override_failure_message(input + " pressed under").is_equal(0)
		# Once it is gone the next press dismisses nothing more, and a click goes to the table
		# again: it reaches the button under.
		await _give(input)
		assert_int(gone[0]).override_failure_message(input).is_equal(1)
		var under_now: int = 1 if input == "click" else 0
		assert_int(pressed[0]).override_failure_message(input + " after").is_equal(under_now)
		# A key last, so the hint names the keys again for what comes after.
		await TestInput.tap_key(self, KEY_SHIFT)
		for node: Node in staged:
			node.queue_free()
		await await_idle_frame()


## One press of input as the player makes it: a click in the window's middle, the confirm
## key or a pad's A.
func _give(input: String) -> void:
	match input:
		"click":
			var middle: Vector2 = get_viewport().get_visible_rect().get_center()
			for is_pressed: bool in [true, false]:
				var click: InputEventMouseButton = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = is_pressed
				click.position = middle
				click.global_position = middle
				click.button_mask = MOUSE_BUTTON_MASK_LEFT if is_pressed else 0
				TestInput.push(self, click)
			await await_idle_frame()
			await await_idle_frame()
		"key":
			await TestInput.tap_key(self, KEY_ENTER)
		"pad":
			await TestInput.tap_pad(self, JOY_BUTTON_A)


## With motion off the result behaves the same: no time takes it down, and it can be
## dismissed as soon as its minimum time has passed.
func test_with_motion_off_the_result_waits_the_same() -> void:
	Settings.set_value("reduced_motion", true)
	var staged: Array[Node] = _stage()
	var moments: TableMoments = staged[0]
	var player: EventPlayer = staged[1]
	_end_round(player)
	await TestWait.until(self, _waiting(moments), "the result to stand")
	# Timed: the subject is that no time takes the result down, so time passes.
	await get_tree().create_timer(Callout.seconds_for(Callout.Tier.TAKEOVER) + 0.5).timeout
	assert_bool(moments.callout.is_waiting()).is_true()
	assert_bool(moments.result.can_let_go()).is_true()
	await TestInput.tap_key(self, KEY_ENTER)
	assert_bool(moments.callout.is_showing()).is_false()
	var idle: Callable = func() -> bool: return player.is_idle()
	await TestWait.until(self, idle, "the queue to play on")


## A replay or a skip shows no result to wait on: the queue plays straight through.
func test_a_skipped_round_end_waits_on_nothing() -> void:
	var staged: Array[Node] = _stage()
	var moments: TableMoments = staged[0]
	var player: EventPlayer = staged[1]
	_end_round(player)
	player.flush()
	assert_bool(moments.callout.is_showing()).is_false()
	assert_bool(player.is_idle()).is_true()


## The line under the result names the space bar while it is a confirm key, the confirm key
## as bound once it is not, and the pad's button once a pad was last used.
func test_the_hint_names_the_key_as_bound() -> void:
	var staged: Array[Node] = _stage()
	var result: ResultBanner = (staged[0] as TableMoments).result
	await TestInput.tap_key(self, KEY_SHIFT)
	assert_str(result.hint()).is_equal(
		tr("banner.go_on").format({"key": KeyBindings.label(KEY_SPACE)})
	)
	await TestInput.tap_pad(self, JOY_BUTTON_X)
	var button: String = tr("controls.pad.a")
	assert_str(result.hint()).is_equal(tr("banner.go_on.pad").format({"button": button}))
	await TestInput.tap_key(self, KEY_SHIFT)
	InputMap.action_erase_events(ResultBanner.CONFIRM)
	var bound: InputEventKey = InputEventKey.new()
	bound.physical_keycode = KEY_F
	InputMap.action_add_event(ResultBanner.CONFIRM, bound)
	assert_str(result.hint()).is_equal(tr("banner.go_on").format({"key": KeyBindings.label(KEY_F)}))


## At the table itself: a real round's end shows over the hand and Play, and the click that
## dismisses it picks no card and presses no table button.
func test_at_the_table_the_click_reaches_nothing_under() -> void:
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	var app: App = AppKit.make(self)
	app.new_run(SEED)
	var table: TableScreen = app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var driver: ControllerScript = ControllerScript.new()
	var ended: Callable = func() -> bool:
		for event: RunEvent in table.player.queued_in_round():
			var ends: bool = event.round_event != null
			if ends and event.round_event.type == RoundEvent.Type.ROUND_ENDED:
				return true
		return false
	var guard: int = 0
	while not ended.call() and guard < 400:
		guard += 1
		table.skip_events()
		assert_bool(driver.act(app.controller)).is_true()
	await TestWait.until(self, _waiting(table.moments), "the round's result to stand")
	await TestWait.until(self, _can_go(table.moments), "the result to be ready to go")
	var picked: Array[int] = app.hand.selected_ids()
	var clicked: Array[int] = [0]
	for button: Node in table.find_children("*", "BaseButton", true, false):
		(button as BaseButton).pressed.connect(func() -> void: clicked[0] += 1)
	# On a card of the hand if one shows, otherwise on a button of the action bar.
	var targets: Array[Node] = table.hand_view.find_children("*", "CardView", true, false)
	targets.append_array(table.actions.find_children("*", "BaseButton", true, false))
	var center: Vector2 = get_tree().root.get_visible_rect().get_center()
	for target: Node in targets:
		if (target as Control).is_visible_in_tree():
			center = (target as Control).get_global_rect().get_center()
			break
	for is_pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_pressed
		click.position = get_tree().root.get_final_transform() * center
		click.global_position = click.position
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if is_pressed else 0
		Input.parse_input_event(click)
		Input.flush_buffered_events()
	await await_idle_frame()
	assert_bool(table.moments.callout.is_waiting()).is_false()
	assert_array(app.hand.selected_ids()).is_equal(picked)
	assert_int(clicked[0]).is_equal(0)
