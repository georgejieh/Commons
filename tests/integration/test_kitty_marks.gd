extends GdUnitTestSuite
## KITTY tabs on the landlord's kitty cards: which cards are marked (including after a Levy
## trade, a plot swap, a play or a resume), that the tab fits whole in the fullest hand at every
## text size, and its contrast. A peasant's hand carries none.

const SEEDS: Array[int] = [4242, 4301, 5101, 7731, 6011, 3307]
const LEDGER: String = "landlords_ledger"
const WAIT_SECONDS: float = 12.0
const STEPS: int = 3000

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _loop() -> RunLoop:
	return _app.controller.run_loop()


## Starts a run with the Ledger and a plot card under Struggle Session and plays to the
## player's first lead as landlord from the second round on. With `swap`, round three has
## Levy and a kitty card in hand is traded into the plot; without, the hand keeps all three
## kitty cards. Round one is played as dealt because its modifiers are already built.
func _stage(swap: bool = true) -> bool:
	for seed_value: int in SEEDS:
		_app.new_run(seed_value)
		var state: RunState = _loop().state
		state.inventory.cadres.assign([LEDGER])
		var plot: CardInstance = CardInstance.new(
			state.take_plot_id(), Ranks.THREE, 0, CardInstance.Origin.PLOT
		)
		state.inventory.plot.append(plot)
		state.boss_id = "struggle_session"
		var ladder: Array[String] = []
		for _round: int in _loop().sets().max_rounds():
			ladder.append(RunState.NO_DEBUFF)
		if swap:
			ladder[2] = "levy"
		state.debuff_ladder = ladder
		if _to_lead(state, plot.id() if swap else -1):
			return true
	return false


func _to_lead(state: RunState, plot_id: int) -> bool:
	var controller: RunController = _app.controller
	var driver: ControllerScript = ControllerScript.new()
	for _step: int in STEPS:
		var is_later_round: bool = state.round_index >= 2
		match controller.awaiting():
			RunController.AWAIT_BID:
				controller.bid(is_later_round)
			RunController.AWAIT_SWAP:
				var kept: Array[int] = _kitty_in_hand()
				var out: Array[int] = []
				var into: Array[int] = []
				if is_later_round and not kept.is_empty() and plot_id >= 0:
					out.append(kept[0])
					into.append(plot_id)
				controller.swap(out, into)
			RunController.AWAIT_PLAY:
				var leads: bool = controller.table.seat_view().public.history.is_empty()
				if is_later_round and state.landlord_seat == Seats.PLAYER and leads:
					var held: int = _kitty_in_hand().size()
					return held < _kitty().size() if plot_id >= 0 else held == _kitty().size()
				driver.act(controller)
			RunController.AWAIT_SET_OVER, RunController.AWAIT_RUN_OVER:
				return false
			_:
				if not driver.act(controller):
					return false
	return false


## The kitty's card IDs, from the round's KITTY_TAKEN event.
func _kitty() -> Array[int]:
	var events: Array[RunEvent] = _loop().events()
	for index: int in range(events.size() - 1, -1, -1):
		var played: RoundEvent = events[index].round_event
		if played != null and played.type == RoundEvent.Type.KITTY_TAKEN:
			return played.card_ids.duplicate()
	return []


func _kitty_in_hand() -> Array[int]:
	var kept: Array[int] = []
	for card: CardInstance in _app.controller.table.player_cards():
		if _kitty().has(card.id()):
			kept.append(card.id())
	return kept


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	for _frame: int in 3:
		await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	return table


func _marked(table: TableScreen) -> Array[int]:
	var marked: Array[int] = []
	for view: CardView in table.hand_view.views():
		if view.shows_kitty():
			marked.append(view.card_id)
	return marked


## The hand's cards that score doubled when played alone, per the run's play preview.
func _doubled() -> Array[int]:
	var params: ScoreParams = Scorer.DEFAULT_PARAMS
	var doubled: Array[int] = []
	for card: CardInstance in _app.controller.table.player_cards():
		var own: float = Scorer.marked_grain(card, params.card_grain[card.base_rank()], params)
		var one: Array[int] = [card.id()]
		if _app.controller.table.preview_play(one).grain > own + 1e-6:
			doubled.append(card.id())
	return doubled


func test_the_marked_cards_are_the_kittys_in_hand_and_the_ones_the_ledger_doubles() -> void:
	assert_bool(_stage()).override_failure_message("no lead as landlord found").is_true()
	var table: TableScreen = await _table()
	var marked: Array[int] = _marked(table)
	assert_array(marked).contains_exactly_in_any_order(_kitty_in_hand())
	assert_array(marked).contains_exactly_in_any_order(_doubled())
	assert_int(marked.size()).is_less(_kitty().size())
	assert_bool(marked.is_empty()).is_false()
	# The tab needs no tooltip.
	for view: CardView in table.hand_view.views():
		assert_str(view.tooltip_text).is_empty()
	assert_str(KittyTab.word()).is_equal("KITTY")
	# A played marked card keeps its tab on the pile.
	var one: Array[int] = [marked[0]]
	assert_int(_app.controller.play(one)).is_equal(RunController.OK)
	var pile: TrickPile = table.pile
	await TestWait.until(
		self, func() -> bool: return pile.top_ids() == one, "the play on the pile", WAIT_SECONDS
	)
	assert_bool(pile.top_views()[0].shows_kitty()).is_true()


## After a save and resume (App.resume_to_screen), the rebuilt table marks the kitty cards
## still held and none other, and the played kitty card on the pile keeps its tab.
func test_a_resumed_round_marks_the_kittys_cards_again() -> void:
	var played: Array[int] = await _kitty_card_on_top()
	(
		assert_bool(played.is_empty())
		. override_failure_message("no kitty card held the pile")
		. is_false()
	)
	var held: Array[int] = _kitty_in_hand()
	assert_int(held.size()).is_equal(2)
	_app.resume_to_screen()
	for _frame: int in 3:
		await await_idle_frame()
	var resumed: TableScreen = _app.switcher.current() as TableScreen
	assert_object(resumed).is_not_null()
	resumed.skip_events()
	await await_idle_frame()
	assert_array(_kitty_in_hand()).contains_exactly_in_any_order(held)
	assert_array(_marked(resumed)).contains_exactly_in_any_order(held)
	var on_pile: CardView = resumed.pile.view_of(played[0])
	assert_object(on_pile).is_not_null()
	assert_bool(on_pile.shows_kitty()).is_true()


## Bids for landlord whenever offered and keeps the hand until the player's first lead as
## landlord. Returns false if the Set ends first.
func _lead_as_landlord() -> bool:
	var controller: RunController = _app.controller
	var driver: ControllerScript = ControllerScript.new()
	for _step: int in STEPS:
		match controller.awaiting():
			RunController.AWAIT_BID:
				controller.bid(true)
			RunController.AWAIT_SWAP:
				controller.swap([], [])
			RunController.AWAIT_PLAY:
				var leads: bool = controller.table.seat_view().public.history.is_empty()
				if _loop().state.landlord_seat == Seats.PLAYER and leads:
					return true
				driver.act(controller)
			RunController.AWAIT_SET_OVER, RunController.AWAIT_RUN_OVER:
				return false
			_:
				if not driver.act(controller):
					return false
	return false


## Plays runs by commands alone, so a save can resume them (`_stage` sets state by hand, which
## a save does not record), until the landlord player leads a kitty card that is still on the
## pile when the turn returns. Returns that card, or an empty array.
func _kitty_card_on_top() -> Array[int]:
	for seed_value: int in SEEDS:
		_app.new_run(seed_value)
		if not _lead_as_landlord():
			continue
		var table: TableScreen = await _table()
		var played: Array[int] = [_marked(table).max()]
		if _app.controller.play(played) != RunController.OK:
			return []
		table.skip_events()
		await await_idle_frame()
		var back: bool = _app.controller.awaiting() == RunController.AWAIT_PLAY
		if back and table.pile.view_of(played[0]) != null:
			return played
	return []


func test_a_peasants_hand_carries_no_tab() -> void:
	_app.new_run(SEEDS[0])
	var driver: ControllerScript = ControllerScript.new()
	for _step: int in STEPS:
		var awaiting: int = _app.controller.awaiting()
		if awaiting == RunController.AWAIT_BID:
			_app.controller.bid(false)
		elif awaiting == RunController.AWAIT_PLAY and _loop().state.landlord_seat != Seats.PLAYER:
			break
		elif not driver.act(_app.controller):
			break
	assert_int(_loop().state.landlord_seat).is_not_equal(Seats.PLAYER)
	var table: TableScreen = await _table()
	assert_array(_marked(table)).is_empty()


## In the fullest hand (twenty cards including the kitty), at every text size and window size,
## exactly the three kitty cards carry a tab, and each tab is on screen, about 20 px above its
## card, narrower than the fan pitch less 2 px, and not covered by later cards. At rest and
## under the cursor lift it avoids the role strip's words; picked, the strip is hidden.
func test_the_tabs_show_whole_in_the_fullest_hand() -> void:
	Settings.set_value("reduced_motion", true)
	assert_bool(_stage(false)).is_true()
	var kitty: Array[int] = _kitty()
	assert_int(kitty.size()).is_equal(3)
	assert_float(KittyTab.shown().end.y).is_equal(0.0)
	assert_float(KittyTab.STANDS).is_equal_approx(20.0, 2.0)
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = await _table()
			var views: Array[CardView] = table.hand_view.views()
			assert_int(views.size()).is_equal(20)
			var context: String = "size %d %s" % [level, screen]
			_check_width(views, context)
			(
				assert_array(_marked(table))
				. override_failure_message(context)
				. contains_exactly_in_any_order(kitty)
			)
			var checked: int = 0
			for index: int in views.size():
				if views[index].shows_kitty():
					await _check_lifts(table, views, index, "%s card %d" % [context, index])
					checked += 1
			assert_int(checked).override_failure_message(context).is_equal(3)


## Checks the marked card at `index` at rest, with the cursor lift and picked.
func _check_lifts(table: TableScreen, views: Array[CardView], index: int, context: String) -> void:
	var view: CardView = views[index]
	var strip: Control = table.desk.you_strip
	assert_bool(strip.is_visible_in_tree()).override_failure_message(context).is_true()
	var words: Rect2 = WordBox.of(table.you)
	var rest: Vector2 = view.position
	for lift: float in [0.0, CardView.CURSOR_LIFT]:
		view.position = rest - Vector2(0.0, lift)
		var lift_context: String = "%s lifted %d" % [context, lift]
		_check_tab(table, views, index, lift_context)
		var tab: Rect2 = _tab_on_screen(view)
		(
			assert_bool(tab.intersects(words))
			. override_failure_message(
				"%s: tab %s on the role strip's words %s" % [lift_context, tab, words]
			)
			. is_false()
		)
	view.position = rest
	_app.hand.select_only([view.card_id] as Array[int])
	await await_idle_frame()
	assert_float(view.position.y).override_failure_message(context).is_less(rest.y)
	assert_bool(view.shows_kitty()).override_failure_message(context).is_true()
	assert_bool(strip.is_visible_in_tree()).override_failure_message(context).is_false()
	_check_tab(table, views, index, "%s picked" % context)
	_app.hand.clear()
	await await_idle_frame()


## The tab's visible part as a bounding box in screen coordinates.
func _tab_on_screen(view: CardView) -> Rect2:
	var shown: Rect2 = KittyTab.shown()
	var to_screen: Transform2D = view.get_global_transform()
	var box: Rect2 = Rect2(to_screen * shown.position, Vector2.ZERO)
	for corner: Vector2 in [
		shown.end, Vector2(shown.end.x, shown.position.y), Vector2(shown.position.x, shown.end.y)
	]:
		box = box.expand(to_screen * corner)
	return box


## Samples a grid of points across the tab: each must be on screen and not covered by any
## later card.
func _check_tab(table: TableScreen, views: Array[CardView], index: int, context: String) -> void:
	var view: CardView = views[index]
	var shown: Rect2 = KittyTab.shown()
	var to_screen: Transform2D = view.get_global_transform()
	var screen: Rect2 = table.get_viewport().get_visible_rect()
	for row: int in 5:
		for column: int in 5:
			var local_point: Vector2 = shown.position + shown.size * Vector2(column, row) / 4.0
			var screen_point: Vector2 = to_screen * local_point
			(
				assert_bool(screen.has_point(screen_point))
				. override_failure_message("%s: tab at %s off the screen" % [context, screen_point])
				. is_true()
			)
			for later: int in range(index + 1, views.size()):
				var later_view: CardView = views[later]
				var in_later: Vector2 = (
					later_view.get_global_transform().affine_inverse() * screen_point
				)
				(
					assert_bool(Rect2(Vector2.ZERO, later_view.size).has_point(in_later))
					. override_failure_message(
						"%s: tab at %s under card %d" % [context, screen_point, later]
					)
					. is_false()
				)


## Checks the tab is narrower than the fan pitch less 2 px, its word fits with padding, and
## the type size never exceeds the Standard size scaled by the text size setting.
func _check_width(views: Array[CardView], context: String) -> void:
	var pitch: float = views[1].position.x - views[0].position.x
	var tab_width: float = KittyTab.cloth().size.x
	(
		assert_float(tab_width)
		. override_failure_message("%s: tab %.1f wide, pitch %.1f" % [context, tab_width, pitch])
		. is_less_equal(pitch - KittyTab.PITCH_ROOM + 0.01)
	)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var type: int = KittyTab.type_size()
	var word_width: float = (
		font.get_string_size(KittyTab.word(), HORIZONTAL_ALIGNMENT_LEFT, -1, type).x
	)
	(
		assert_float(word_width + KittyTab.PAD * 2.0)
		. override_failure_message(
			"%s: word %.1f does not fit %.1f" % [context, word_width, tab_width]
		)
		. is_less_equal(tab_width + 0.01)
	)
	assert_int(type).override_failure_message(context).is_less_equal(TextSize.px(KittyTab.TYPE))
	var caps: float = font.get_ascent(type) - WordBox.cap_drop(font, type)
	print(
		(
			"KITTY TAB %s: %d px type, %.1f px capitals, %.1f px wide"
			% [context, type, caps, tab_width]
		)
	)


## The tab cloth contrasts with the palest sky behind the hand at 4:1 or more, and its word
## with the cloth at 4.5:1 or more, at minimum and maximum wear. Luminance contrast, so it
## also holds in grayscale.
func test_the_tab_and_its_word_stand_off_the_sky() -> void:
	# The palest sky behind the hand at Standard text size.
	var sky: Color = Color8(250, 228, 185)
	for wear: float in [BowlGrime.BASE_WEAR, 1.0]:
		var cloth: Color = KittyTab.cloth_colour(wear)
		var cloth_on_sky: float = Contrast.ratio(cloth, sky)
		var word: float = Contrast.ratio(KittyTab.word_colour(wear), cloth)
		print(
			(
				"KITTY TAB wear %.2f: cloth on sky %.2f, word on cloth %.2f"
				% [wear, cloth_on_sky, word]
			)
		)
		assert_float(cloth_on_sky).is_greater_equal(4.0)
		assert_float(word).is_greater_equal(4.5)
	# The cover must differ from the signal vermilion by luminance.
	var vermilion: float = Contrast.ratio(TableDesk.DESK.ledger_cover, ScreenKit.RED)
	assert_float(vermilion).is_greater(1.3)
