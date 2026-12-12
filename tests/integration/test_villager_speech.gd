extends GdUnitTestSuite
## Villagers at the table: speech lines come from data with valid moods, string keys and
## known conditions, a Set played through the table speaks one cards-left line per
## announcement, and the dossier shows what was seen.

const SEED: int = 4301
const BOOK: SpeechBook = preload("res://data/ui/speech_book.tres")
const RULES: SpeechRules = preload("res://data/ui/speech_rules.tres")
## The fewest ordinary lines an event's shared pool holds, and the most heard one's.
const POOL_LEAST: int = 8
const PASS_LEAST: int = 12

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
		var played: RoundEvent = event.round_event
		if played.type == RoundEvent.Type.ANNOUNCED and played.seat != 0:
			_announced[played.seat] = _announced.get(played.seat, 0) + 1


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
	var echo: TableSpeech = reopened.speech
	assert_int(echo.lines_said()).is_equal(0)


func _on_spoke_any(_seat: int, _event: String, _line: SpeechLine) -> void:
	_said_any += 1
