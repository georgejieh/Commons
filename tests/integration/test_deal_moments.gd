extends GdUnitTestSuite
## What a deal shows before the bid, on screen (ADR 0043): in the Handicap's Set the cards
## it sets aside lie face up on the pile under a note that names them and the boss, and are
## swept off, unless motion is reduced, and the rules slip names them either way. The Set's
## first deal, made before the table opens, plays the same as the table opens, over the
## kitty the Tally Clerk shows, which comes back after; a table built again does not play
## it twice, and a run continued from its save does not play the round it resumes in. The
## kitty lies face up under its note, still on a replay, until the seat is chosen.

const SEED: int = 4242
const KITTY: String = "51,52,53"
## The Cadre that shows the player the kitty before the bid.
const CLERK: String = "the_tally_clerk"
const HANDICAP: ModifierDef = preload("res://data/modifiers/bosses/the_handicap.tres")
## Every other official, as if each had already run, so the Year's official is the Handicap.
const OFFICIALS: Array[String] = ["struggle_session", "requisition", "great_leap", "the_purge"]
## A Year in which the Handicap sets two cards aside.
const YEAR: int = 4
## The most commands a test gives before the next deal: far more than a round takes.
const MOST_COMMANDS: int = 400
## Seconds the table may take to play a round's end and the next deal.
const DEAL_WAIT: float = 30.0

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


## The table at the Handicap's Set, its first deal made before the table was shown. kind
## is the run's: a full run's save continues as the same Set. cadres are held from the
## start.
func _handicap_table(
	kind: RunIdentity.Kind = RunIdentity.Kind.DEMO, cadres: Array[String] = []
) -> TableScreen:
	var state: RunState = RunState.new(SEED)
	state.identity.kind = kind
	state.year = YEAR
	state.set_type = RunState.SetType.BOSS
	state.officials_used.assign(OFFICIALS)
	state.inventory.cadres.assign(cadres)
	var loop: RunLoop = RunLoop.new(state, RunScript.bots())
	loop.start_set()
	assert_str(loop.state.boss_id).is_equal(HANDICAP.id)
	_app.controller.resume(loop, Saves.run_service())
	return await _table()


## Gives the player's commands, each one's events played at once before the next, until a
## command deals again and sets cards aside. That command's events are left to play at the
## table's pace. Fails the test when no deal comes.
func _deal_again(table: TableScreen) -> void:
	var dealt: Array[bool] = [false]
	var watch: Callable = func(event: RunEvent) -> void:
		dealt[0] = dealt[0] or event.type == RunEvent.Type.CARDS_SET_ASIDE
	_app.controller.event_emitted.connect(watch)
	var script: ControllerScript = ControllerScript.new()
	for _command: int in MOST_COMMANDS:
		table.skip_events()
		if _app.controller.awaiting() == RunController.AWAIT_SWAP:
			_app.controller.swap([], [])
		elif not script.act(_app.controller):
			break
		if dealt[0]:
			break
	_app.controller.event_emitted.disconnect(watch)
	assert_bool(dealt[0]).override_failure_message("no deal set cards aside").is_true()


func _aside() -> Array[CardInstance]:
	return _app.controller.run_loop().set_aside_cards()


func _aside_names() -> String:
	var names: PackedStringArray = []
	for card: CardInstance in _aside():
		names.append(CardName.of(card))
	return ", ".join(names)


## The note over the set-aside cards of the round in progress.
func _aside_note() -> String:
	return tr("beat.set_aside").format({"name": tr(HANDICAP.name_key), "cards": _aside_names()})


func _aside_ids() -> Array[int]:
	var ids: Array[int] = []
	for card: CardInstance in _aside():
		ids.append(card.id())
	return ids


## Waits for the note over the round's set-aside cards, which lie on the pile, then for
## them to be swept off.
func _assert_laid_and_swept(table: TableScreen) -> void:
	var beats: DealMoments = table.deal_beats
	var noted: Callable = func() -> bool: return beats.note_text() == _aside_note()
	await TestWait.at_table(self, table, noted, "the note over the set-aside cards", DEAL_WAIT)
	assert_array(table.pile.top_ids()).contains_exactly_in_any_order(_aside_ids())
	var gone: Callable = func() -> bool: return not table.pile.top_ids().has(_aside_ids()[0])
	await TestWait.until(self, gone, "the set-aside cards to be swept off")


func test_set_aside_cards_lie_on_the_pile_and_are_swept_off() -> void:
	var table: TableScreen = await _handicap_table()
	var beats: DealMoments = table.deal_beats
	var pile: TrickPile = table.pile
	_deal_again(table)
	assert_int(_aside().size()).is_equal(HandicapEffect.count_at(HANDICAP.parameters, YEAR))
	var said: String = tr("beat.set_aside").format(
		{"name": tr(HANDICAP.name_key), "cards": _aside_names()}
	)
	var noted: Callable = func() -> bool: return beats.note_text() == said
	await TestWait.at_table(self, table, noted, "the note over the set-aside cards", DEAL_WAIT)
	var ids: Array[int] = []
	for card: CardInstance in _aside():
		ids.append(card.id())
	assert_array(pile.top_ids()).contains_exactly_in_any_order(ids)
	var swept: Callable = func() -> bool:
		return pile.card_count() == 0 and beats.note_text().is_empty()
	await TestWait.until(self, swept, "the set-aside cards to be swept off")
	await _assert_slip_names_them(table)


func test_under_reduced_motion_the_slip_alone_names_the_set_aside_cards() -> void:
	Settings.set_value("reduced_motion", true)
	var table: TableScreen = await _handicap_table()
	var beats: DealMoments = table.deal_beats
	var pile: TrickPile = table.pile
	var seen: Array[String] = []
	var look: Callable = func(event: RunEvent) -> void:
		if event.type == RunEvent.Type.CARDS_SET_ASIDE:
			seen.append("%s|%d" % [beats.note_text(), pile.card_count()])
	table.player.played.connect(look)
	_deal_again(table)
	var played: Callable = func() -> bool: return not seen.is_empty()
	await TestWait.at_table(self, table, played, "the set-aside to play at the table", DEAL_WAIT)
	assert_array(seen).is_equal(["|0"])
	await _assert_slip_names_them(table)


## Once the table has played what it was given, the rules slip names the boss and the
## cards it set aside.
func _assert_slip_names_them(table: TableScreen) -> void:
	var idle: Callable = table.player.is_idle
	await TestWait.at_table(self, table, idle, "the table to play out the deal", DEAL_WAIT)
	var slip: String = table.debuffs.lines.get_parsed_text()
	assert_str(slip).contains(tr(HANDICAP.name_key))
	assert_str(slip).contains(tr("table.set_aside").format({"cards": _aside_names()}))


func _table() -> TableScreen:
	_app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	return _app.switcher.current()


func test_the_kitty_seen_lies_face_up_until_the_seat_is_chosen() -> void:
	for reduced: bool in [false, true]:
		Settings.set_value("reduced_motion", reduced)
		var table: TableScreen = await _table()
		var beats: DealMoments = table.deal_beats
		var pile: TrickPile = table.pile
		pile.clear()
		beats.on_event(RunEvent.new(RunEvent.Type.KITTY_SEEN, 0, 0, 0.0, KITTY), false)
		assert_bool(beats.kitty_shown()).is_true()
		assert_int(pile.card_count()).is_equal(3)
		assert_str(beats.note_text()).is_equal(tr("table.kitty_seen"))
		beats.on_event(RunEvent.new(RunEvent.Type.LANDLORD_CHOSEN, 1, 1), false)
		assert_bool(beats.kitty_shown()).is_false()
		assert_int(pile.card_count()).is_zero()
		assert_str(beats.note_text()).is_empty()
		# Rejoined mid-bid, the replay lays the kitty there still.
		beats.on_event(RunEvent.new(RunEvent.Type.KITTY_SEEN, 0, 0, 0.0, KITTY), true)
		assert_bool(beats.kitty_shown()).is_true()
		assert_int(pile.card_count()).is_equal(3)
		beats.on_event(RunEvent.new(RunEvent.Type.DEALT), false)
		assert_bool(beats.kitty_shown()).is_false()


## The kitty's note keeps one pad by its words' ink inside the paper's printed rule, at the
## sides as over and under, at every text size (fix 12: 7 px at the sides, 12 to 15 over
## and under).
func test_the_kitty_note_has_one_pad() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		var beats: DealMoments = table.deal_beats
		beats.on_event(RunEvent.new(RunEvent.Type.KITTY_SEEN, 0, 0, 0.0, KITTY), true)
		await await_idle_frame()
		var note: Control = beats.find_children("*", "PanelContainer", false, false)[0]
		var words: Label = note.find_children("*", "Label", false, false)[0]
		var font: Font = words.get_theme_font("font")
		var px: int = words.get_theme_font_size("font_size")
		var line: TextLine = TextLine.new()
		line.add_string(words.text, font, px)
		var ink: Rect2 = TypeInk.box(line.get_rid())
		ink.position += words.global_position + Vector2(0.0, font.get_ascent(px))
		var rule: Rect2 = note.get_global_rect().grow(-SheetPad.RULE)
		var pads: Array[float] = [
			ink.position.x - rule.position.x,
			ink.position.y - rule.position.y,
			rule.end.x - ink.end.x,
			rule.end.y - ink.end.y,
		]
		var said: String = "text %d: pads %s" % [level, pads]
		assert_float(pads.max() - pads.min()).override_failure_message(said).is_less_equal(2.0)
		beats.on_event(RunEvent.new(RunEvent.Type.LANDLORD_CHOSEN, 1, 1), false)
	Settings.set_value(TextSize.SETTING, 0)


func test_the_first_deal_lays_its_set_aside_cards_as_the_table_opens() -> void:
	var table: TableScreen = await _handicap_table()
	assert_int(_aside().size()).is_equal(HandicapEffect.count_at(HANDICAP.parameters, YEAR))
	await _assert_laid_and_swept(table)
	assert_str(table.deal_beats.note_text()).is_empty()
	assert_int(table.pile.card_count()).is_zero()
	await _assert_slip_names_them(table)


func test_the_kitty_comes_back_after_the_first_deal_sets_cards_aside() -> void:
	var table: TableScreen = await _handicap_table(RunIdentity.Kind.DEMO, [CLERK])
	var beats: DealMoments = table.deal_beats
	await _assert_laid_and_swept(table)
	var laid: Callable = func() -> bool: return beats.kitty_shown()
	await TestWait.until(self, laid, "the kitty laid back on the pile")
	assert_int(table.pile.card_count()).is_equal(3)
	assert_str(beats.note_text()).is_equal(tr("table.kitty_seen"))


func test_a_table_built_again_does_not_lay_them_again() -> void:
	var table: TableScreen = await _handicap_table()
	await _assert_laid_and_swept(table)
	_app.reopen()
	await await_idle_frame()
	var again: TableScreen = _app.switcher.current()
	assert_object(again).is_not_same(table)
	assert_str(again.deal_beats.note_text()).is_empty()
	assert_int(again.pile.card_count()).is_zero()


## A bid hurried through the first deal's beat takes the set-aside cards off the pile with
## the seat's choosing, so none is left under the round's plays.
func test_a_bid_hurried_through_the_beat_leaves_no_set_aside_card() -> void:
	var table: TableScreen = await _handicap_table()
	var beats: DealMoments = table.deal_beats
	var noted: Callable = func() -> bool: return beats.note_text() == _aside_note()
	await TestWait.at_table(self, table, noted, "the note over the set-aside cards", DEAL_WAIT)
	var ids: Array[int] = _aside_ids()
	# A claim each turn: someone takes the seat, and the deal is never made again.
	for _command: int in MOST_COMMANDS:
		if _app.controller.awaiting() != RunController.AWAIT_BID:
			break
		assert_int(_app.controller.bid(true)).is_equal(RunLoop.Reason.OK)
	table.skip_events()
	assert_int(_app.controller.run.landlord_seat()).is_not_equal(Seats.NONE)
	for card_id: int in table.pile.top_ids():
		(
			assert_bool(ids.has(card_id))
			. override_failure_message("a set-aside card lies on")
			. is_false()
		)


## A run continued from its save, as on a later launch, which knows nothing of the round
## the last one played.
func test_a_run_continued_from_its_save_does_not_lay_them_as_it_opens() -> void:
	var table: TableScreen = await _handicap_table(RunIdentity.Kind.FULL)
	await _assert_laid_and_swept(table)
	table.skip_events()
	assert_bool(ControllerScript.new().act(_app.controller)).is_true()
	DealMoments.forget()
	_app.resume_to_screen()
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TABLE)
	var resumed: TableScreen = _app.switcher.current()
	assert_object(resumed).is_not_same(table)
	assert_array(_aside()).is_not_empty()
	assert_str(resumed.deal_beats.note_text()).is_empty()
