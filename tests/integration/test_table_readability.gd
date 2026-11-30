extends GdUnitTestSuite
## What the table makes plain at a glance: the trick pile shows the play to beat on top,
## upright with every rank in view; one villager talks at a time; court cards and
## jokers read as picture cards; and a debuff that re-ranks cards is in view on the
## table and on the cards it changes.

## A seed whose first Set reaches Criticism Meeting (2s rank as 3s) in round 3.
const SEED: int = 3
const RANK_DEBUFF: String = "criticism_meeting"
const CARD_SCENE: PackedScene = preload("res://ui/cards/card_view.tscn")
## How much of each card in a play must show: enough for its rank and suit.
const SHOWN_WIDTH: float = 40.0

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value("reduced_motion", SettingsStore.DEFAULTS.get("reduced_motion"))
	Saves.run_service().delete()


func test_the_newest_play_lies_on_top_upright_with_every_rank_showing() -> void:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var pile: TrickPile = table.pile
	pile.show_play(_cards([0, 1]), Vector2.ZERO)
	pile.show_play(_cards([10, 11, 12, 13, 14]), Vector2.ZERO)
	var looks: Callable = func() -> Array:
		var seen: Array = []
		for child: Node in pile.get_children():
			var view: CardView = child as CardView
			if view != null:
				seen.append([view.get_global_transform(), view.modulate])
		return seen
	await TestWait.still(self, looks, "the plays to land")
	assert_int(pile.play_count()).is_equal(2)
	assert_array(pile.top_ids()).is_equal([10, 11, 12, 13, 14])
	var top: Array[CardView] = pile.top_views()
	var tilt: float = TrickPile.PLAY_TILT + TrickPile.CARD_TILT
	for index: int in top.size():
		var view: CardView = top[index]
		assert_float(absf(view.rotation)).is_less_equal(tilt)
		assert_float(view.modulate.v).is_equal_approx(1.0, 0.001)
		if index > 0:
			var step: float = view.position.x - top[index - 1].position.x
			assert_float(step).is_greater_equal(SHOWN_WIDTH)
	for child: Node in pile.get_children():
		var buried: CardView = child as CardView
		if buried != null and not top.has(buried):
			assert_float(buried.modulate.v).is_less(0.9)


func test_every_card_of_a_fresh_deal_shows_its_face() -> void:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var hand_view: HandView = table.hand_view
	hand_view.show_cards()
	hand_view.deal_in()
	var dealt: Callable = func() -> bool:
		return hand_view.views().all(func(view: CardView) -> bool: return view.modulate.a == 1.0)
	await TestWait.until(self, dealt, "every card to be dealt in")
	var shown: int = 0
	for child: Node in hand_view.get_children():
		var view: CardView = child as CardView
		if view == null or not view.visible:
			continue
		shown += 1
		var rank: Label = view.get_node("Frame/Rank")
		assert_str(rank.text).is_not_empty()
		assert_float(view.modulate.a).is_equal_approx(1.0, 0.001)
		assert_float(rank.get_global_rect().size.x).is_greater(0.0)
	assert_int(shown).is_equal(_app.hand.cards().size())


func test_the_same_play_lands_the_same_way() -> void:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var pile: TrickPile = table.pile
	Settings.set_value("reduced_motion", true)
	var motion: TableMotion = table.motion
	motion.set_still(true)
	pile.show_play(_cards([5, 6, 7]), Vector2.ZERO)
	var first: Array[Vector2] = _spots(pile.top_views())
	pile.clear()
	pile.show_play(_cards([5, 6, 7]), Vector2.ZERO)
	assert_array(_spots(pile.top_views())).is_equal(first)
	Settings.set_value("reduced_motion", false)


func test_a_second_villager_waits_until_the_first_finishes() -> void:
	var first: SeatPanel = auto_free(SeatPanel.new())
	var second: SeatPanel = auto_free(SeatPanel.new())
	add_child(first)
	add_child(second)
	first.seat = 1
	second.seat = 2
	var speech: TableSpeech = TableSpeech.new()
	var seats: Dictionary[int, SeatPanel] = {1: first, 2: second}
	speech.setup(seats)
	first.say("You going to play that?", PackedFloat32Array([0.1, 0.2, 0.3]))
	speech.say(2, "pass")
	assert_int(speech.waiting_count()).is_equal(1)
	assert_str(second.speech()).is_empty()
	var typed: Callable = func() -> bool: return not first.is_typing()
	await TestWait.until(self, typed, "the first line to type out")
	assert_bool(first.is_typing()).is_false()
	assert_int(speech.waiting_count()).is_equal(0)
	assert_str(second.speech()).is_not_empty()


func test_a_villagers_line_goes_when_they_act_again() -> void:
	var first: SeatPanel = auto_free(SeatPanel.new())
	var second: SeatPanel = auto_free(SeatPanel.new())
	add_child(first)
	add_child(second)
	first.seat = 1
	second.seat = 2
	var speech: TableSpeech = TableSpeech.new()
	var seats: Dictionary[int, SeatPanel] = {1: first, 2: second}
	speech.setup(seats)
	speech.say(1, "bomb")
	speech.say(2, "won")
	assert_str(first.speech()).is_not_empty()
	var single: Pattern = Pattern.new(
		Pattern.Type.SINGLE, Ranks.FIVE, 1, 1, PackedByteArray(), Ranks.FIVE
	)
	var ids: Array[int] = [0]
	speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PLAYED, 1, ids, single)))
	assert_str(first.speech()).is_empty()
	assert_str(second.speech()).is_not_empty()


## A villager who takes a seat someone has called says a grab's line, never "I'll call":
## the arrival's own lesson on the grab had Wang say it under "Grabbed the seat".
func test_a_grab_is_spoken_as_a_grab_and_the_next_bidding_as_a_call() -> void:
	var first: SeatPanel = auto_free(SeatPanel.new())
	var second: SeatPanel = auto_free(SeatPanel.new())
	add_child(first)
	add_child(second)
	first.seat = 1
	second.seat = 2
	var speech: TableSpeech = TableSpeech.new()
	speech.hurrying = true
	var seats: Dictionary[int, SeatPanel] = {1: first, 2: second}
	speech.setup(seats)
	var said: Array[String] = []
	speech.spoke.connect(
		func(_seat: int, event: String, _line: SpeechLine) -> void: said.append(event)
	)
	# The player calls, a villager grabs it, the other passes: seat then bid.
	for bid: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 0)]:
		speech.on_event(RunEvent.new(RunEvent.Type.BID, bid.x, bid.y))
	assert_array(said).is_equal(["grab", "no_call"])
	assert_str(first.speech()).is_not_equal(tr("speech.call.1"))
	# The round starts, so the next bidding opens on an empty seat.
	speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_STARTED, 1)))
	said.clear()
	speech.on_event(RunEvent.new(RunEvent.Type.BID, 2, 1))
	assert_array(said).is_equal(["call"])


## A Cadre works for the player's household (ADR 0039): a collective scoring one says it
## counts for the teammate too, and a rank Cadre or a debuff says nothing of the kind.
func test_a_cadre_that_pays_the_teammate_says_so() -> void:
	var line: String = tr("modifier.counts_for_teammate")
	assert_bool(_app.controller.items.counts_for_teammate("canteen")).is_true()
	assert_str(ScreenKit.rule_text(_app.controller, "canteen")).contains(line)
	for modifier_id: String in ["promotion_of_the_masses", RANK_DEBUFF]:
		assert_bool(_app.controller.items.counts_for_teammate(modifier_id)).is_false()
		assert_str(ScreenKit.rule_text(_app.controller, modifier_id)).not_contains(line)


func test_keywords_explain_themselves() -> void:
	var marked: String = Keywords.mark("Your plays gain 5 Grain and lose 1 Zeal.")
	assert_str(marked).contains("[url=grain]")
	assert_str(marked).contains("[url=zeal]")
	var zeal: String = Keywords.wrapped(tr("keyword.zeal.text"))
	assert_str(Keywords.tip("Your plays lose 1 Zeal.")).is_equal(zeal)
	assert_str(Keywords.tip("Pass.")).is_empty()
	# A keyword reads as a link, in any case and in the plural, as it was written.
	var kickers: String = Keywords.mark("Your kickers score.")
	assert_str(kickers).contains("[url=kicker]")
	assert_str(kickers).contains("[u]kickers[/u]")
	assert_array(Array(Keywords.found("While you are landlord, kitty cards count."))).is_equal(
		["landlord", "kitty"]
	)
	for line: String in Keywords.wrapped(tr("keyword.audit.text")).split("\n"):
		assert_int(line.length()).is_less_equal(Keywords.WRAP_COLUMNS)
	# Every keyword has a name and a meaning in the string table.
	for id: String in Keywords.TERMS:
		assert_str(tr("keyword.%s.name" % id)).is_not_equal("keyword.%s.name" % id)
		assert_str(Keywords.meaning(id)).is_not_equal("keyword.%s.text" % id)
	# Every keyword's markup parses: nothing of the tags is left in the shown text.
	var shown: RichTextLabel = auto_free(RichTextLabel.new())
	shown.bbcode_enabled = true
	add_child(shown)
	var plain: String = "Grain × Zeal goes to the Commons; Bombs and kickers, the kitty, an Audit."
	shown.text = Keywords.mark(plain)
	assert_str(shown.get_parsed_text()).is_equal(plain)


func test_court_cards_and_jokers_are_picture_cards() -> void:
	var view: CardView = auto_free(CARD_SCENE.instantiate())
	add_child(view)
	for rank: int in Ranks.COUNT:
		var card: CardInstance = Deck.new().card(_deck_id(rank))
		view.bind(card)
		var picture: bool = rank >= Ranks.JACK and rank <= Ranks.KING
		picture = picture or rank >= Ranks.SMALL_JOKER
		assert_bool(view.is_picture_card()).override_failure_message(str(rank)).is_equal(picture)
		var art: TextureRect = view.get_node("Frame/Picture")
		if picture:
			assert_float(art.size.x).is_greater(view.size.x * 0.85)
		else:
			assert_float(art.size.x).is_less(view.size.x * 0.6)


func test_a_fold_names_the_rank_a_card_counts_as() -> void:
	var folded: PackedByteArray = Ranks.identity_map()
	folded[Ranks.TWO] = folded[Ranks.THREE]
	assert_int(HandModel.fold(Ranks.TWO, folded)).is_equal(Ranks.THREE)
	assert_int(HandModel.fold(Ranks.THREE, folded)).is_equal(-1)
	assert_int(HandModel.fold(Ranks.ACE, folded)).is_equal(-1)
	var inverted: PackedByteArray = PackedByteArray()
	for rank: int in Ranks.COUNT:
		inverted.append(Ranks.COUNT - 1 - rank)
	for rank: int in Ranks.COUNT:
		assert_int(HandModel.fold(rank, inverted)).is_equal(-1)


func test_a_rank_debuff_shows_on_the_table_and_on_the_cards_it_changes() -> void:
	# Put in force from round 2 by hand, in a Quota no one meets, so every round plays.
	_app.controller.start_run(SEED, RunScript.bots(), DebuffScript.hard_sets())
	var loop: RunLoop = _app.controller.run_loop()
	loop.state.debuff_ladder.assign(["", RANK_DEBUFF, "", ""])
	assert_array(_app.controller.items.ladder()).contains([RANK_DEBUFF])
	_app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var driver: ControllerScript = ControllerScript.new()
	var saw_note: bool = false
	var saw_strip: bool = false
	for _turn: int in 800:
		if _app.switcher.current_id() != ScreenId.TABLE or (saw_note and saw_strip):
			break
		# The table is built afresh for each round, so look it up every turn.
		var table: TableScreen = _app.switcher.current()
		table.skip_events()
		await await_idle_frame()
		if _app.switcher.current() != table:
			continue
		var strip: DebuffStrip = table.debuffs
		var hand_view: HandView = table.hand_view
		var active: bool = _app.controller.items.active_debuff_ids().has(RANK_DEBUFF)
		var title: String = tr("modifier.%s.name" % RANK_DEBUFF)
		assert_bool(strip.shown_text().contains(title)).is_equal(active)
		saw_strip = saw_strip or active
		saw_note = saw_note or (active and _twos_marked(hand_view))
		_press(table, driver)
	assert_bool(saw_strip).is_true()
	assert_bool(saw_note).is_true()


## The cheat sheet test's moves, which reach round 3 on this seed: decline every bid.
func _press(table: TableScreen, driver: ControllerScript) -> void:
	match _app.controller.awaiting():
		RunController.AWAIT_BID:
			table.actions.decline.pressed.emit()
		RunController.AWAIT_NEED:
			table.need_panel.declared.emit(ControllerScript.NEED)
		RunController.AWAIT_PLAY:
			var ids: Array[int] = driver.choose_play(_app.controller)
			if ids.is_empty():
				table.actions.pass_turn.pressed.emit()
				return
			for card_id: int in ids:
				_app.hand.toggle(card_id)
			table.actions.play.pressed.emit()


## True when the fan holds a 2 and every 2 in it says it ranks as a 3.
func _twos_marked(hand_view: HandView) -> bool:
	var note: String = tr("card.rank_as").format({"rank": tr(CardView.RANK_KEYS[Ranks.THREE])})
	var ranks: Dictionary[int, int] = {}
	for card: CardInstance in _app.hand.cards():
		ranks[card.id()] = card.base_rank()
	var twos: int = 0
	for child: Node in hand_view.get_children():
		var view: CardView = child as CardView
		if view == null or not view.visible or ranks.get(view.card_id, -1) != Ranks.TWO:
			continue
		twos += 1
		if view.rank_note() != note:
			return false
		# A 2 that ranks as a 3 is sorted with the 3s: only 3s and 2s sit to its left.
		for other: Node in hand_view.get_children():
			var left: CardView = other as CardView
			if left == null or not left.visible or left.get_index() >= view.get_index():
				continue
			var rank: int = ranks.get(left.card_id, -1)
			if rank != Ranks.THREE and rank != Ranks.TWO:
				return false
	return twos > 0


func _cards(deck_ids: Array[int]) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	for deck_id: int in deck_ids:
		cards.append(Deck.new().card(deck_id))
	return cards


func _spots(views: Array[CardView]) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for view: CardView in views:
		spots.append(Vector2(view.position.x, view.rotation))
	return spots


## The first deck ID with this rank.
func _deck_id(rank: int) -> int:
	for deck_id: int in 54:
		if Deck.new().card(deck_id).base_rank() == rank:
			return deck_id
	return -1
