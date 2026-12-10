extends GdUnitTestSuite
## The kitty's cards at the table: once the player takes the kitty as landlord, its cards in
## the hand have their top left corner turned down (KittyFold), learned from the round's
## KITTY_TAKEN event, and say "From the kitty." when hovered; a kitty card that left the
## hand, by a Levy trade or a plot swap, takes no mark with it, and the marked cards are
## exactly those Landlord's Ledger doubles, in a round with Struggle Session, Levy and a
## plot swap in it. A marked card played lands on the pile folded. The fold shows in the
## fullest hand, twenty cards, clear of the next card and of the rank, at every text size in
## both windows. A round saved and resumed folds them again, on the pile too. A peasant's
## hand carries none.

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
	for view: CardView in table.hand_view.views():
		var said: String = tr("card.kitty") if view.shows_kitty() else ""
		assert_str(view.tooltip_text).is_equal(said)
	assert_str(tr("card.kitty")).is_equal("From the kitty.")
	# Played, a marked card lands on the pile folded.
	var one: Array[int] = [marked[0]]
	assert_int(_app.controller.play(one)).is_equal(RunController.OK)
	var pile: TrickPile = table.pile
	await TestWait.until(
		self, func() -> bool: return pile.top_ids() == one, "the play on the pile", WAIT_SECONDS
	)
	assert_bool(pile.top_views()[0].shows_kitty()).is_true()


## A round saved after the landlord played a kitty card and resumed as Continue resumes it
## (App.resume_to_screen): the table, made again from the save, folds the kitty's cards
## still held and no other, and the card played lies folded on the pile, under a villager's
## play that beat it.
func test_a_resumed_round_folds_the_kittys_cards_again() -> void:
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


func test_a_peasants_hand_carries_no_fold() -> void:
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
## every text size in both windows exactly those three show the fold, and the fold, were it
## turned down on any card of the hand, would lie inside the card's cut corner, in the
## strip the next card leaves showing, and above and left of the rank's ink, for every
## rank and both jokers.
func test_the_fold_shows_in_the_fullest_hand_clear_of_the_rank() -> void:
	assert_bool(_stage(false)).is_true()
	var kitty: Array[int] = _kitty()
	assert_int(kitty.size()).is_equal(3)
	assert_float(KittyFold.CORNER).is_equal(CardStock.CORNERS[0])
	for point: Vector2 in KittyFold.corner() + KittyFold.flap():
		(
			assert_bool(_in_outline(point))
			. override_failure_message("%s off the card" % point)
			. is_true()
		)
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = await _table()
			var views: Array[CardView] = table.hand_view.views()
			assert_int(views.size()).is_equal(20)
			var where: String = "size %d %s" % [level, screen]
			(
				assert_array(_marked(table))
				. override_failure_message(where)
				. contains_exactly_in_any_order(kitty)
			)
			for index: int in views.size():
				var next: CardView = views[index + 1] if index + 1 < views.size() else null
				_check_fold(views[index], next, "%s card %d" % [where, index])
			# Every rank's ink, jokers' words too, whichever the kitty held.
			var last: CardView = views[-1]
			for rank: int in Ranks.COUNT:
				var id: int = (
					rank * 4 if rank < Ranks.SMALL_JOKER else 52 + rank - Ranks.SMALL_JOKER
				)
				last.bind(CardInstance.new(id, rank, 0, CardInstance.Origin.DECK))
				_check_fold(last, null, "%s rank %d" % [where, rank])


## Whether a point in card pixels lies inside the card's outline at its top left, where the
## corner is cut round (CardStock.CORNERS).
func _in_outline(point: Vector2) -> bool:
	var radius: float = CardStock.CORNERS[0]
	if not Rect2(Vector2.ZERO, CardStock.CARD).has_point(point):
		return false
	if point.x >= radius or point.y >= radius:
		return true
	return point.distance_to(Vector2(radius, radius)) <= radius + 0.01


func _check_fold(view: CardView, next: CardView, where: String) -> void:
	# The rank's ink on the card, in card pixels: its capitals' tops and its first letter's
	# left edge, as the font draws them.
	var rank: Label = view.rank_label
	var px: int = rank.get_theme_font_size("font_size")
	var font: Font = rank.get_theme_font("font")
	var ink_top: float = rank.position.y + WordBox.cap_drop(font, px)
	var ink_left: float = rank.position.x + WordBox.bearings(font, px, rank.text.left(1)).x
	var to_screen: Transform2D = view.frame_panel.get_global_transform()
	for point: Vector2 in KittyFold.flap():
		for shifted: Vector2 in [point, point + KittyFold.SHADOW]:
			var on_rank: bool = shifted.x >= ink_left and shifted.y >= ink_top
			assert_bool(on_rank).override_failure_message("%s: fold on the rank" % where).is_false()
			if next != null:
				var on_next: Vector2 = (
					next.get_global_transform().affine_inverse() * (to_screen * shifted)
				)
				var covered: bool = Rect2(Vector2.ZERO, next.size).has_point(on_next)
				assert_bool(covered).override_failure_message("%s: fold covered" % where).is_false()
