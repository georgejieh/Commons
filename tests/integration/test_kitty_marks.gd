extends GdUnitTestSuite
## The kitty's cards at the table: once the player takes the kitty as landlord, its cards in
## the hand carry a tab of the ledger's oxblood cover tucked behind them with KITTY on it
## (KittyTab), learned from the round's KITTY_TAKEN event, and need no tip; a kitty card
## that left the hand, by a Levy trade or a plot swap, takes no mark with it, and the marked
## cards are exactly those Landlord's Ledger doubles, in a round with Struggle Session, Levy
## and a plot swap in it. A marked card played lands on the pile with its tab. In the
## fullest hand, twenty cards, every tab shows whole, above its card's top edge, under no
## other card and on the screen, never wider than the fan's pitch less 2 px, at every text
## size in both windows, and a marked card lifted by the cursor or picked keeps its tab off
## the role strip's words. The tab stands off the poster's palest sky and its word off the
## tab, in colour and in gray. A round saved and resumed marks them again, on the pile too.
## A peasant's hand carries none.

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


## A run holding the Ledger and a plot card, under Struggle Session, played to the
## player's first lead as landlord from the second round on. When swap is true Levy stands
## in the third round and a kitty card still in hand has gone into the plot; when false the
## hand holds all three of the kitty's cards. Round one is played as dealt, since its
## modifiers were built before these were given.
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
		var later: bool = state.round_index >= 2
		match controller.awaiting():
			RunController.AWAIT_BID:
				controller.bid(later)
			RunController.AWAIT_SWAP:
				var kept: Array[int] = _kitty_in_hand()
				var out: Array[int] = []
				var into: Array[int] = []
				if later and not kept.is_empty() and plot_id >= 0:
					out.append(kept[0])
					into.append(plot_id)
				controller.swap(out, into)
			RunController.AWAIT_PLAY:
				var leads: bool = controller.table.seat_view().public.history.is_empty()
				if later and state.landlord_seat == Seats.PLAYER and leads:
					var held: int = _kitty_in_hand().size()
					return held < _kitty().size() if plot_id >= 0 else held == _kitty().size()
				driver.act(controller)
			RunController.AWAIT_SET_OVER, RunController.AWAIT_RUN_OVER:
				return false
			_:
				if not driver.act(controller):
					return false
	return false


## The kitty's card IDs as the round's KITTY_TAKEN named them.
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


## The hand's cards the Ledger doubles played alone, through the run's own preview.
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
	# The tab says what it is: no card carries a tip for it.
	for view: CardView in table.hand_view.views():
		assert_str(view.tooltip_text).is_empty()
	assert_str(KittyTab.word()).is_equal("KITTY")
	# Played, a marked card lands on the pile with its tab.
	var one: Array[int] = [marked[0]]
	assert_int(_app.controller.play(one)).is_equal(RunController.OK)
	var pile: TrickPile = table.pile
	await TestWait.until(
		self, func() -> bool: return pile.top_ids() == one, "the play on the pile", WAIT_SECONDS
	)
	assert_bool(pile.top_views()[0].shows_kitty()).is_true()


## A round saved after the landlord played a kitty card and resumed as Continue resumes it
## (App.resume_to_screen): the table, made again from the save, marks the kitty's cards
## still held and no other, and the card played lies on the pile with its tab, under a
## villager's play that beat it.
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


## Bids for the landlord's seat each time it is offered and keeps the hand, through the
## run's commands, to the player's first lead as landlord; false if the Set ends first.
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


## Plays runs by their commands alone, so a save resumes them (the other tests' stage sets
## the run's state by hand, which a save does not record), until one where the player,
## landlord, leads a kitty card and it still lies on the pile, beaten or not, when the turn
## comes back.
## Returns that card, or nothing.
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


## The fullest hand, the landlord's twenty cards with all three of the kitty's in it: at
## every text size in both windows exactly those three carry the tab, and each tab shows
## whole: on the screen, standing about 20 px above its card's top edge, no wider than the
## fan's pitch less 2 px, and under none of the cards laid over it. At rest and lifted by
## the cursor, while the role strip stands, it keeps off the strip's words; picked, it
## rises with its card and the strip stands down.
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
			var where: String = "size %d %s" % [level, screen]
			_check_width(views, where)
			(
				assert_array(_marked(table))
				. override_failure_message(where)
				. contains_exactly_in_any_order(kitty)
			)
			var checked: int = 0
			for index: int in views.size():
				if views[index].shows_kitty():
					await _check_lifts(table, views, index, "%s card %d" % [where, index])
					checked += 1
			assert_int(checked).override_failure_message(where).is_equal(3)


## The marked card at index at rest, under the cursor's lift and picked.
func _check_lifts(table: TableScreen, views: Array[CardView], index: int, where: String) -> void:
	var view: CardView = views[index]
	var strip: Control = table.desk.you_strip
	assert_bool(strip.is_visible_in_tree()).override_failure_message(where).is_true()
	var words: Rect2 = WordBox.of(table.you)
	var rest: Vector2 = view.position
	for lift: float in [0.0, CardView.CURSOR_LIFT]:
		view.position = rest - Vector2(0.0, lift)
		var said: String = "%s lifted %d" % [where, lift]
		_check_tab(table, views, index, said)
		var tab: Rect2 = _tab_on_screen(view)
		(
			assert_bool(tab.intersects(words))
			. override_failure_message(
				"%s: tab %s on the role strip's words %s" % [said, tab, words]
			)
			. is_false()
		)
	view.position = rest
	_app.hand.select_only([view.card_id] as Array[int])
	await await_idle_frame()
	assert_float(view.position.y).override_failure_message(where).is_less(rest.y)
	assert_bool(view.shows_kitty()).override_failure_message(where).is_true()
	assert_bool(strip.is_visible_in_tree()).override_failure_message(where).is_false()
	_check_tab(table, views, index, "%s picked" % where)
	_app.hand.clear()
	await await_idle_frame()


## The tab's showing part on the screen, as the box round its corners.
func _tab_on_screen(view: CardView) -> Rect2:
	var shown: Rect2 = KittyTab.shown()
	var to_screen: Transform2D = view.get_global_transform()
	var box: Rect2 = Rect2(to_screen * shown.position, Vector2.ZERO)
	for corner: Vector2 in [
		shown.end, Vector2(shown.end.x, shown.position.y), Vector2(shown.position.x, shown.end.y)
	]:
		box = box.expand(to_screen * corner)
	return box


## Points across the tab's showing part, on a grid: each on the screen, outside its own
## card and under none of the cards laid over it.
func _check_tab(table: TableScreen, views: Array[CardView], index: int, where: String) -> void:
	var view: CardView = views[index]
	var shown: Rect2 = KittyTab.shown()
	var to_screen: Transform2D = view.get_global_transform()
	var screen: Rect2 = table.get_viewport().get_visible_rect()
	for row: int in 5:
		for column: int in 5:
			var at: Vector2 = shown.position + shown.size * Vector2(column, row) / 4.0
			var on: Vector2 = to_screen * at
			(
				assert_bool(screen.has_point(on))
				. override_failure_message("%s: tab at %s off the screen" % [where, on])
				. is_true()
			)
			for later: int in range(index + 1, views.size()):
				var over: CardView = views[later]
				var local: Vector2 = over.get_global_transform().affine_inverse() * on
				(
					assert_bool(Rect2(Vector2.ZERO, over.size).has_point(local))
					. override_failure_message("%s: tab at %s under card %d" % [where, on, later])
					. is_false()
				)


## The tab no wider than the fan's pitch less 2 px, its word whole on it with its pads, and
## the word as large as that bound allows at the text size now: never past the Standard
## size's growth.
func _check_width(views: Array[CardView], where: String) -> void:
	var pitch: float = views[1].position.x - views[0].position.x
	var wide: float = KittyTab.cloth().size.x
	(
		assert_float(wide)
		. override_failure_message("%s: tab %.1f wide, pitch %.1f" % [where, wide, pitch])
		. is_less_equal(pitch - KittyTab.PITCH_ROOM + 0.01)
	)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var type: int = KittyTab.type_size()
	var said: float = font.get_string_size(KittyTab.word(), HORIZONTAL_ALIGNMENT_LEFT, -1, type).x
	(
		assert_float(said + KittyTab.PAD * 2.0)
		. override_failure_message("%s: word %.1f does not fit %.1f" % [where, said, wide])
		. is_less_equal(wide + 0.01)
	)
	assert_int(type).override_failure_message(where).is_less_equal(TextSize.px(KittyTab.TYPE))
	var caps: float = font.get_ascent(type) - WordBox.cap_drop(font, type)
	print("KITTY TAB %s: %d px type, %.1f px capitals, %.1f px wide" % [where, type, caps, wide])


## The tab's cloth stands off the poster's palest sky behind the hand at 4:1 or more, and
## its word off the cloth at 4.5:1 or more, at stage 0 and at the most wear; contrast by
## luminance, so it holds in gray as in colour.
func test_the_tab_and_its_word_stand_off_the_sky() -> void:
	# The palest sky behind the hand in the twenty-first render, at Standard.
	var sky: Color = Color8(250, 228, 185)
	for worn: float in [BowlGrime.BASE_WEAR, 1.0]:
		var cloth: Color = KittyTab.cloth_colour(worn)
		var on_sky: float = Contrast.ratio(cloth, sky)
		var word: float = Contrast.ratio(KittyTab.word_colour(worn), cloth)
		print("KITTY TAB wear %.2f: cloth on sky %.2f, word on cloth %.2f" % [worn, on_sky, word])
		assert_float(on_sky).is_greater_equal(4.0)
		assert_float(word).is_greater_equal(4.5)
	# Not the signal's vermilion: darker by luminance, plainly.
	var vermilion: float = Contrast.ratio(TableDesk.DESK.ledger_cover, ScreenKit.RED)
	assert_float(vermilion).is_greater(1.3)
