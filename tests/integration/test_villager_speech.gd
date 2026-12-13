extends GdUnitTestSuite
## Villager speech at the table: data lines have valid moods, string keys and known conditions;
## a Set played through the table speaks one cards-left line per announcement; the dossier
## shows what was seen. A condition gives its lines at the rules' share and never when it does
## not hold, and a happening is said once, the first in the rules' order first.

const SEED: int = 4301
const BOOK: SpeechBook = preload("res://data/ui/speech_book.tres")
const RULES: SpeechRules = preload("res://data/ui/speech_rules.tres")
## Fewest ordinary lines an event's shared pool holds, and for pass, the most heard event.
const POOL_LEAST: int = 8
const PASS_LEAST: int = 12
## Fewest lines a condition has across all events.
const CONDITION_LEAST: int = 4
## Number of lines a share is counted over.
const PICKS: int = 40

var _app: App
var _announced: Dictionary[int, int] = {}
var _spoken: Dictionary[int, int] = {}
var _said_any: int = 0


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Saves.run_service().delete()


func test_every_event_has_lines_with_keys_and_known_moods() -> void:
	for event: String in SpeechBook.EVENTS:
		var least: int = PASS_LEAST if event == "pass" else POOL_LEAST
		assert_int(BOOK.lines_for(event).size()).override_failure_message(event).is_greater_equal(
			least
		)
	var lines: Array[SpeechLine] = BOOK.lines.duplicate()
	var families: Array[FamilyDef] = []
	families.append_array(RunDefaults.VILLAGE.families)
	families.append_array(RunDefaults.VILLAGE.youth_templates)
	for family: FamilyDef in families:
		if family.speech != null:
			lines.append_array(family.speech.lines)
	for line: SpeechLine in lines:
		assert_array(SpeechBook.EVENTS).contains([line.event])
		assert_str(tr(line.text_key)).is_not_equal(line.text_key)
		if not line.mood.is_empty():
			assert_bool(VoiceScript.DEFAULT.moods.has(line.mood)).is_true()
		# Every condition a line names is one the picker knows; a slogan names none.
		assert_bool(RULES.knows(line.condition)).override_failure_message(line.text_key).is_true()
		if line.mood == SpeechBook.SLOGAN:
			assert_str(line.condition).is_empty()
	# The memory conditions name the epilogue's dispositions, as the seats view gives them.
	for disposition: String in SpeechConditions.DISPOSITION.values():
		assert_array(Endings.DISPOSITIONS).contains([disposition])
	for condition: String in RULES.once:
		assert_array(RULES.order).contains([condition])
	for condition: String in RULES.order:
		var count: int = 0
		for event: String in SpeechBook.EVENTS:
			count += BOOK.conditioned(event, condition).size()
		assert_int(count).override_failure_message(condition).is_greater_equal(CONDITION_LEAST)


func test_the_same_salt_picks_the_same_line() -> void:
	for salt: int in 20:
		assert_object(BOOK.pick("pass", salt)).is_same(BOOK.pick("pass", salt))


func test_each_announcement_is_spoken_once_and_the_dossier_fills() -> void:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var speech: TableSpeech = table.speech
	speech.spoke.connect(_on_spoke)
	_app.controller.event_emitted.connect(_on_event)
	await _play_set(table)
	_app.controller.event_emitted.disconnect(_on_event)
	var total: int = 0
	for seat: int in range(1, Seats.COUNT):
		assert_int(_spoken.get(seat, 0)).is_equal(_announced.get(seat, 0))
		total += _announced.get(seat, 0)
	assert_int(total).is_greater(0)
	var dossier: DossierScreen = _app.show_screen(ScreenId.DOSSIER)
	await await_idle_frame()
	var state: RunState = _app.controller.state_copy()
	for seat: int in range(1, Seats.COUNT):
		var family: String = state.table[seat]
		var bids: int = state.observations.count(family, Observations.Kind.BIDS)
		var called: int = state.observations.count(family, Observations.Kind.CALLS)
		var calls: String = tr("dossier.calls").format({"called": called, "bids": bids})
		assert_array(Array(dossier.entries(seat))).contains([calls])
	_app.back()
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_not_equal(ScreenId.DOSSIER)


func _on_event(event: RunEvent) -> void:
	if event.type == RunEvent.Type.ROUND:
		var inner_event: RoundEvent = event.round_event
		if inner_event.type == RoundEvent.Type.ANNOUNCED and inner_event.seat != 0:
			_announced[inner_event.seat] = _announced.get(inner_event.seat, 0) + 1


func _on_spoke(seat: int, event: String, _line: SpeechLine) -> void:
	if event == "cards_left":
		_spoken[seat] = _spoken.get(seat, 0) + 1


func _play_set(table: TableScreen) -> void:
	var driver: ControllerScript = ControllerScript.new()
	for _turn: int in 600:
		if _app.switcher.current_id() != ScreenId.TABLE:
			return
		table.skip_events()
		if _app.switcher.current_id() != ScreenId.TABLE:
			return
		match _app.controller.awaiting():
			RunController.AWAIT_BID:
				table.actions.decline.pressed.emit()
			RunController.AWAIT_NEED:
				table.need_panel.declared.emit(ControllerScript.NEED)
			RunController.AWAIT_PLAY:
				var ids: Array[int] = driver.choose_play(_app.controller)
				if ids.is_empty():
					table.actions.pass_turn.pressed.emit()
				else:
					for card_id: int in ids:
						_app.hand.toggle(card_id)
					table.actions.play.pressed.emit()
		await await_idle_frame()


## Coming back to the table mid-Set replays its events silently: nothing is said twice.
func test_reopening_the_table_says_nothing_again() -> void:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var speech: TableSpeech = table.speech
	speech.spoke.connect(_on_spoke_any)
	var driver: ControllerScript = ControllerScript.new()
	for _turn: int in 200:
		if _said_any >= 3 or _app.controller.awaiting() == RunController.AWAIT_SET_OVER:
			break
		table.skip_events()
		driver.act(_app.controller)
		await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	assert_int(_said_any).is_greater(0)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TABLE)
	# The new table replays the Set inside show_screen, so count what its speech said.
	var reopened: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	reopened.skip_events()
	await await_idle_frame()
	var reopened_speech: TableSpeech = reopened.speech
	assert_int(reopened_speech.lines_said()).is_equal(0)


func _on_spoke_any(_seat: int, _event: String, _line: SpeechLine) -> void:
	_said_any += 1


## The same events and the same state give the same lines, conditioned ones among them.
func test_the_same_events_give_the_same_lines() -> void:
	var first: Array[String] = _said_over(_bidding_and_bomb())
	var second: Array[String] = _said_over(_bidding_and_bomb())
	assert_array(first).is_equal(second)
	assert_array(first).contains(["seat_taken", "bombed"])


## Returns events where the player grabs the seat Li called, then bombs Li's play: Li's next
## pass says the grab, once, and the bomb waits for the pass after, in the rules' order.
func _bidding_and_bomb() -> Array[RunEvent]:
	var single: Pattern = Pattern.new(
		Pattern.Type.SINGLE, Ranks.FIVE, 1, 1, PackedByteArray(), Ranks.FIVE
	)
	var bomb: Pattern = Pattern.new(
		Pattern.Type.BOMB, Ranks.NINE, 4, 1, PackedByteArray(), Ranks.NINE
	)
	var none: Array[int] = []
	var one_card: Array[int] = [1]
	var four_cards: Array[int] = [2, 3, 4, 5]
	return [
		RunEvent.new(RunEvent.Type.DEALT),
		RunEvent.new(RunEvent.Type.BID, Seats.RIGHT, 1),
		RunEvent.new(RunEvent.Type.BID, Seats.PLAYER, 1),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_STARTED, Seats.PLAYER)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PLAYED, Seats.RIGHT, one_card, single)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PLAYED, Seats.PLAYER, four_cards, bomb)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.RIGHT, none)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.RIGHT, none)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.RIGHT, none)),
	]


## Returns the condition of each line the villagers say over `events` ("" for an ordinary
## line), at a table with no run behind it.
func _said_over(events: Array[RunEvent]) -> Array[String]:
	var speech: TableSpeech = _bare_speech()
	var said: Array[String] = []
	speech.spoke.connect(
		func(_seat: int, _event: String, line: SpeechLine) -> void: said.append(line.condition)
	)
	for event: RunEvent in events:
		speech.on_event(event)
	return said


## Returns a TableSpeech over two bare seats that shows every line at once.
func _bare_speech(app: App = null, queue: EventPlayer = null) -> TableSpeech:
	var seats: Dictionary[int, SeatPanel] = {}
	for seat: int in [Seats.RIGHT, Seats.LEFT]:
		var panel: SeatPanel = auto_free(SeatPanel.new())
		add_child(panel)
		panel.seat = seat
		seats[seat] = panel
	var speech: TableSpeech = TableSpeech.new()
	speech.hurrying = true
	speech.setup(seats, app, queue)
	return speech


## A happening is said once: the grab at Li's first pass after it, the bomb at the next,
## then ordinary lines; a caught claim at the villager's next pass, and the player's at
## each villager's.
func test_a_happening_is_said_once_in_the_rules_order() -> void:
	var said: Array[String] = _said_over(_bidding_and_bomb())
	# Li's call, then its three passes; the player's own bid and bomb say nothing.
	assert_array(said).is_equal(["", "seat_taken", "bombed", ""])
	assert_int(RULES.order.find("seat_taken")).is_less(RULES.order.find("bombed"))
	var none: Array[int] = []
	var audit: Array[RunEvent] = [
		RunEvent.new(RunEvent.Type.AUDITED, Seats.LEFT, 1),
		RunEvent.new(RunEvent.Type.AUDITED, Seats.PLAYER, 1),
		RunEvent.new(RunEvent.Type.DEALT),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.LEFT, none)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.LEFT, none)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.RIGHT, none)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.LEFT, none)),
		RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.RIGHT, none)),
	]
	assert_array(_said_over(audit)).is_equal(["caught", "you_caught", "you_caught", "", ""])


## Two villagers with the same thing to say never say the same line in a round: the player's
## caught claim at each one's pass, and the rent each paid at the round's end. Holds however
## many lines one of them said before, which changes what it would pick.
func test_two_villagers_never_say_the_same_conditioned_line_in_a_round() -> void:
	var none: Array[int] = []
	for lines_before: int in 7:
		var queue: EventPlayer = auto_free(EventPlayer.new())
		var speech: TableSpeech = _bare_speech(null, queue)
		var keys: Array[String] = []
		speech.spoke.connect(
			func(_seat: int, _event: String, line: SpeechLine) -> void:
				if not line.condition.is_empty():
					keys.append(line.text_key)
		)
		for _pass: int in lines_before:
			speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, Seats.LEFT, none)))
		speech.on_event(RunEvent.new(RunEvent.Type.AUDITED, Seats.PLAYER, 1))
		speech.on_event(RunEvent.new(RunEvent.Type.DEALT))
		speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_STARTED, Seats.PLAYER)))
		for seat: int in [Seats.LEFT, Seats.RIGHT]:
			speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, seat, none)))
		queue.push(RunEvent.new(RunEvent.Type.STAKES_PAID, Seats.PLAYER, 1, 12.0))
		speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_ENDED, Seats.PLAYER)))
		queue.flush()
		var distinct: Dictionary[String, bool] = {}
		for key: String in keys:
			distinct[key] = true
		var message: String = "%d lines before: %s" % [lines_before, keys]
		assert_int(keys.size()).override_failure_message(message).is_equal(4)
		assert_int(distinct.size()).override_failure_message(message).is_equal(4)


## An ordinary line is not said twice at the table in a round while its event has one
## nobody has said: two villagers passing in turn go through every pass line before either
## says one again, and after that neither says the line the other said last.
func test_two_villagers_never_share_an_ordinary_line_while_one_is_left() -> void:
	var speech: TableSpeech = _bare_speech()
	var keys: Array[String] = []
	speech.spoke.connect(
		func(_seat: int, _event: String, line: SpeechLine) -> void: keys.append(line.text_key)
	)
	var none: Array[int] = []
	var pass_pool_size: int = TableSpeech.BOOK.lines_for("pass").size()
	speech.on_event(RunEvent.new(RunEvent.Type.DEALT))
	speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_STARTED, Seats.PLAYER)))
	for turn: int in pass_pool_size + 6:
		var seat: int = Seats.LEFT if turn % 2 == 0 else Seats.RIGHT
		speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, seat, none)))
	assert_int(keys.size()).is_equal(pass_pool_size + 6)
	var distinct: Dictionary[String, bool] = {}
	for key: String in keys.slice(0, pass_pool_size):
		distinct[key] = true
	assert_int(distinct.size()).override_failure_message(str(keys)).is_equal(pass_pool_size)
	for index: int in range(1, keys.size()):
		assert_str(keys[index]).override_failure_message(str(keys)).is_not_equal(keys[index - 1])
	# A new deal, and the lines may be said again.
	speech.on_event(RunEvent.new(RunEvent.Type.DEALT))
	keys.clear()
	for seat: int in [Seats.LEFT, Seats.RIGHT]:
		speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.PASSED, seat, none)))
	assert_str(keys[0]).is_not_equal(keys[1])


## As the landlord the player takes rent from both villagers, or the two seize the
## player's share: each says so once, in place of its lost or won line. With nothing moved,
## or a villager the landlord, both say their ordinary lines.
func test_rent_and_seizure_are_said_in_place_of_lost_and_won() -> void:
	var queue: EventPlayer = auto_free(EventPlayer.new())
	var speech: TableSpeech = _bare_speech(null, queue)
	var said: Array[String] = []
	speech.spoke.connect(
		func(_seat: int, event: String, line: SpeechLine) -> void:
			said.append("%s %s" % [event, line.condition])
	)
	# Per case: landlord, seat that went out, stakes logged (1 rent, 0 seized, -1 none), and
	# what the two villagers say.
	var cases: Array[Array] = [
		[Seats.PLAYER, Seats.PLAYER, 1, ["lost rent_paid", "lost rent_paid"]],
		[Seats.RIGHT, Seats.RIGHT, 1, ["won ", "lost "]],
		[Seats.PLAYER, Seats.LEFT, 0, ["won seized", "won seized"]],
		[Seats.PLAYER, Seats.PLAYER, -1, ["lost ", "lost "]],
	]
	for case: Array in cases:
		said.clear()
		var landlord: int = case[0]
		speech.on_event(RunEvent.new(RunEvent.Type.DEALT))
		speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_STARTED, landlord)))
		if case[2] >= 0:
			queue.push(RunEvent.new(RunEvent.Type.STAKES_PAID, landlord, case[2], 12.0))
		speech.on_event(RunEvent.wrap(RoundEvent.new(RoundEvent.Type.ROUND_ENDED, case[1])))
		assert_array(said).override_failure_message(str(case)).is_equal(case[3])
		queue.flush()


## A lasting condition gives its lines at the rules' share of a villager's lines, with
## a line left each time, and never while it does not hold: a hungry household.
func test_a_lasting_condition_takes_its_share_and_none_when_it_does_not_hold() -> void:
	assert_bool(_app.new_run(SEED, true)).is_true()
	var state: RunState = _app.controller.run_loop().state
	var family_id: String = state.table[Seats.RIGHT]
	for hunger: int in [0, RunDefaults.METERS.villager_hungry]:
		state.villager_hunger[family_id] = hunger
		var speech: TableSpeech = _bare_speech(_app)
		var said: Array[String] = []
		speech.spoke.connect(
			func(_seat: int, _event: String, line: SpeechLine) -> void: said.append(line.condition)
		)
		for _pick: int in PICKS:
			# A fresh deal each time, so a conditioned line is always left to say.
			speech.on_event(RunEvent.new(RunEvent.Type.DEALT))
			speech.say(Seats.RIGHT, "pass")
		var hungry_lines: int = said.count("hungry")
		assert_int(said.count("")).is_equal(PICKS - hungry_lines)
		if hunger == 0:
			assert_int(hungry_lines).is_equal(0)
		else:
			var share: float = float(hungry_lines) / PICKS
			assert_float(share).is_between(RULES.share - 0.1, RULES.share + 0.1)


## Hungry and watched at once, the hunger is said first, as the rules order them; once its
## lines for the round are said, the watch's come, then ordinary lines.
func test_the_first_condition_in_the_rules_order_is_said_first() -> void:
	assert_bool(_app.new_run(SEED, true)).is_true()
	var state: RunState = _app.controller.run_loop().state
	var family_id: String = state.table[Seats.RIGHT]
	state.villager_hunger[family_id] = RunDefaults.METERS.villager_hungry
	state.villager_denunciation[family_id] = RunDefaults.METERS.villager_watched
	assert_int(RULES.order.find("hungry")).is_less(RULES.order.find("watched"))
	var speech: TableSpeech = _bare_speech(_app)
	var said: Array[String] = []
	speech.spoke.connect(
		func(_seat: int, _event: String, line: SpeechLine) -> void:
			if not line.condition.is_empty():
				said.append(line.condition)
	)
	for _pick: int in PICKS:
		speech.say(Seats.RIGHT, "pass")
	var hungry_count: int = _app.seat_speech(Seats.RIGHT).conditioned("pass", "hungry").size()
	hungry_count += BOOK.conditioned("pass", "hungry").size()
	var watched_count: int = BOOK.conditioned("pass", "watched").size()
	watched_count += _app.seat_speech(Seats.RIGHT).conditioned("pass", "watched").size()
	var expected: Array[String] = []
	for _line: int in hungry_count:
		expected.append("hungry")
	for _line: int in watched_count:
		expected.append("watched")
	assert_array(said).is_equal(expected)
