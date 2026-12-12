extends GdUnitTestSuite
## Levy and Redistribution played from a real round through the table's own event queue,
## frame by frame until it drains, with motion and without (fix 20): the note never stands
## before the kitty's event has played, a card is drawn in one place (never in the fan and
## in flight at once, never in the fan before it comes or after it leaves), a landlord
## player's kitty is in the hand before the first move, each note stands its hold, and the
## hand ends as the run holds it. Redistribution passes the most cards the pool's has it pass.

const SEED: int = 4242
## The most frames a round's moves are watched for.
const MOST_FRAMES: int = 3000
## How far short of its hold a note's counted time may fall, in seconds: rounding only.
const CLOCK_SLACK: float = 0.001
## The words a debuff's note starts with, by its ID.
const NAMES: Dictionary[String, String] = {"levy": "Levy", "redistribution": "Redistribution"}

var _app: App
## The moves the command _play_into_moves stopped on made, in order.
var _round_moves: Array[RunEvent] = []


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	_app.controller.start_run(SEED, RunScript.bots(), DebuffScript.hard_sets())


func after_test() -> void:
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


func _loop() -> RunLoop:
	return _app.controller.run_loop()


func test_a_levy_draws_each_card_in_one_place() -> void:
	await _check_debuff("levy")


func test_a_redistribution_draws_each_card_in_one_place() -> void:
	var most: int = DebuffScript.definition("redistribution").parameters[RedistributionEffect.CARDS]
	assert_int(most).is_greater_equal(2)
	await _check_debuff("redistribution")


## Levy in force from the second round and Redistribution from the third, so the third has
## both: every note that goes up starts with the name of the debuff whose move it shows,
## and both are heard.
func test_a_note_names_the_debuff_that_moved_the_cards_with_both_in_force() -> void:
	var ladder: Array[String] = [RunState.NO_DEBUFF, "levy", "redistribution"]
	while ladder.size() < _loop().sets().max_rounds():
		ladder.append(RunState.NO_DEBUFF)
	_loop().state.debuff_ladder.assign(ladder)
	var table: TableScreen = await _play_into_moves(2)
	assert_object(table).override_failure_message("never reached").is_not_null()
	if table == null:
		return
	var expected: PackedStringArray = []
	for event: RunEvent in _round_moves:
		if event.seat == Seats.PLAYER or event.value == Seats.PLAYER:
			expected.append(NAMES[event.debuff])
	var said: PackedStringArray = []
	var beats: DebuffMoments = table.debuff_beats
	for _frame: int in MOST_FRAMES:
		await await_idle_frame()
		await _let_result_go(table)
		var text: String = beats.note_text()
		if not text.is_empty() and (said.is_empty() or said[said.size() - 1] != text):
			said.append(text)
		if table.player.is_idle() and not beats.is_playing() and text.is_empty():
			break
	assert_int(said.size()).is_equal(expected.size())
	for index: int in mini(said.size(), expected.size()):
		assert_str(said[index]).starts_with(expected[index] + ":")
	assert_bool(expected.size() > 0 and said.size() > 0).is_true()


## The debuff in force from the Set's second round: that round watched with motion, the
## third without.
func _check_debuff(debuff_id: String) -> void:
	var ladder: Array[String] = [RunState.NO_DEBUFF, debuff_id, RunState.NO_DEBUFF]
	while ladder.size() < _loop().sets().max_rounds():
		ladder.append(RunState.NO_DEBUFF)
	_loop().state.debuff_ladder.assign(ladder)
	for round_index: int in [1, 2]:
		var reduced: bool = round_index == 2
		Settings.set_value("reduced_motion", reduced)
		var where: String = "%s %s" % [debuff_id, "reduced" if reduced else "motion"]
		var table: TableScreen = await _play_into_moves(round_index)
		assert_object(table).override_failure_message(where + ": never reached").is_not_null()
		if table == null:
			return
		var problems: PackedStringArray = await _watch(table, where)
		assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## Plays the player's seat, the table skipped, until a command makes the round's moves, and
## returns the table they are queued on, unplayed; null if no command does.
func _play_into_moves(round_index: int) -> TableScreen:
	var driver: ControllerScript = ControllerScript.new()
	_app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	for _turn: int in 800:
		if _app.switcher.current_id() != ScreenId.TABLE:
			return null
		var table: TableScreen = _app.switcher.current()
		var made: int = _moves().size()
		if not driver.act(_app.controller):
			return null
		if _loop().state.round_index == round_index and _moves().size() > made:
			_round_moves = _moves().slice(made)
			return table
		table.skip_events()
		await await_idle_frame()
	return null


## The round before the moves ends on its result, which stands until it is let go: the
## confirm key lets it go once it may, as the player does (ADR 0046).
func _let_result_go(table: TableScreen) -> void:
	if table.moments.result.can_let_go():
		await TestInput.tap_key(self, KEY_ENTER)


## The Set's CARDS_PASSED events so far.
func _moves() -> Array[RunEvent]:
	var found: Array[RunEvent] = []
	for event: RunEvent in _app.controller.set_events():
		if event.type == RunEvent.Type.CARDS_PASSED:
			found.append(event)
	return found


## Lets the table play its queue in real time and reads every frame until it drains.
func _watch(table: TableScreen, where: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	var beats: DebuffMoments = table.debuff_beats
	var coming: Array[int] = []
	for event: RunEvent in _round_moves:
		if event.value == Seats.PLAYER:
			coming.append_array(event.listed())
	var gone: Array[int] = []
	var kitty: Array[int] = []
	var seen: Dictionary[String, bool] = {"kitty": false, "yours": false, "moved": false}
	var heard: Callable = func(event: RunEvent) -> void:
		_heard(event, _fan(table), [coming, gone, kitty], seen, where, problems)
	table.player.played.connect(heard)
	var stood: Dictionary[String, float] = {}
	var up: String = ""
	var counts: Dictionary = {
		"played": 0,
		"kitty": 0,
		"due": null,
		"noted": 0,
		"moved": false,
		"prev": [Dealer.HAND_SIZE, Dealer.HAND_SIZE]
	}
	var touching: Array[RunEvent] = []
	var stood_at: Dictionary[RunEvent, Array] = {}
	var tallied: Callable = func(event: RunEvent) -> void:
		_tally(event, table, counts, touching, stood_at)
	table.player.played.connect(tallied)
	var last_frame: float = 0.0
	for _frame: int in MOST_FRAMES:
		await await_idle_frame()
		await _let_result_go(table)
		var fan: Array[int] = _fan(table)
		var at: String = "%s at %d ms" % [where, Time.get_ticks_msec()]
		for card_id: int in beats.flying_ids():
			if fan.has(card_id):
				problems.append("%s: card %d in the fan and in flight" % [at, card_id])
		for card_id: int in fan:
			if coming.has(card_id) or gone.has(card_id):
				problems.append(
					"%s: card %d in the fan before it came or after it left" % [at, card_id]
				)
		var text: String = beats.note_text()
		_check_counts(table, counts, at, problems)
		if text != up and not text.is_empty():
			counts["due"] = touching[counts["noted"]] if counts["noted"] < touching.size() else null
			counts["noted"] += 1
		if counts["due"] != null and not beats.is_playing():
			_check_risen(table, counts["due"], stood_at[counts["due"]], at, problems)
			counts["due"] = null
		counts["prev"] = [_shown(table, Seats.RIGHT), _shown(table, Seats.LEFT)]
		if not text.is_empty() and not seen["kitty"]:
			problems.append("%s: the note %s stands before the kitty" % [at, text])
		# A note is timed on the game's clock, the frames' own lengths added up from the
		# frame that put it up to the last it stood through, as its hold is counted: a slow
		# frame, which the wall clock reads as a note cut short, cannot fail it.
		if text != up and not text.is_empty():
			stood[text] = last_frame
		up = text
		if not up.is_empty():
			stood[up] += get_process_delta_time()
		last_frame = get_process_delta_time()
		if table.player.is_idle() and not beats.is_playing() and text.is_empty():
			break
	table.player.played.disconnect(heard)
	table.player.played.disconnect(tallied)
	_check_stood(stood, beats, where, problems)
	var held: Array[int] = []
	for card: CardInstance in _app.controller.table.player_cards():
		held.append(card.id())
	held.sort()
	var fan_now: Array[int] = _fan(table)
	fan_now.sort()
	if fan_now != held:
		problems.append("%s: the hand ends as %s, the run holds %s" % [where, fan_now, held])
	return problems


## As each event plays: the cards the table has made leave the deck's count, the kitty's
## when it is taken and the plays', and a move that touches the player has its seats'
## counts as they stood before it landed noted.
func _tally(
	event: RunEvent,
	table: TableScreen,
	counts: Dictionary,
	touching: Array[RunEvent],
	stood_at: Dictionary[RunEvent, Array]
) -> void:
	if event.type == RunEvent.Type.ROUND:
		var round_event: RoundEvent = event.round_event
		if round_event.type == RoundEvent.Type.KITTY_TAKEN:
			counts["kitty"] = round_event.card_ids.size()
			counts["played"] = 0
		elif round_event.type == RoundEvent.Type.PLAYED:
			counts["played"] += round_event.cards.size()
	elif event.type == RunEvent.Type.CARDS_PASSED:
		if DebuffMoments.touches_you(event):
			counts["moved"] = true
			touching.append(event)
			var prev: Array = counts["prev"]
			stood_at[event] = prev.duplicate()
		# A move that takes no time of its own lands in the frame of the one before it.
		counts["prev"] = [_shown(table, Seats.RIGHT), _shown(table, Seats.LEFT)]


## The count a seat shows, or -1 for the player's, which the fan holds.
func _shown(table: TableScreen, seat: int) -> int:
	return table.seats[seat].shown_cards if table.seats.has(seat) else -1


## With nothing in flight the fan and the two seats' counts hold every card the table has
## dealt and not seen played: the deck, less the kitty until it is taken and the plays so far.
func _check_counts(
	table: TableScreen, counts: Dictionary, at: String, problems: PackedStringArray
) -> void:
	if table.debuff_beats.is_playing() or not table.debuff_beats.flying_ids().is_empty():
		return
	if not counts["moved"]:
		return
	# A card still rising into the hand as the deal comes in counts: it is already in the fan.
	var fan: int = 0
	for view: CardView in table.hand_view.views():
		fan += 1 if view.visible else 0
	var held: int = fan + _shown(table, Seats.RIGHT) + _shown(table, Seats.LEFT)
	var wanted: int = Dealer.SEATS * Dealer.HAND_SIZE + counts["kitty"] - counts["played"]
	if held != wanted:
		problems.append("%s: the table shows %d cards, not %d" % [at, held, wanted])


## By the time a move's note stands with nothing in flight, each villager's count is what
## has reached it and not yet left it: the move's own cards, and those of a move between the
## villagers that flew under the note. A Levy's receiving seat reads more than it did.
func _check_risen(
	table: TableScreen, event: RunEvent, was: Array, at: String, problems: PackedStringArray
) -> void:
	var landed: Array[RunEvent] = [event]
	var next: int = _round_moves.find(event) + 1
	if not UiMotion.reduced() and next < _round_moves.size():
		if not DebuffMoments.touches_you(_round_moves[next]):
			landed.append(_round_moves[next])
	for seat: int in [Seats.RIGHT, Seats.LEFT]:
		var expected: int = int(was[seat - 1])
		for move: RunEvent in landed:
			expected += move.listed().size() * (int(move.value == seat) - int(move.seat == seat))
		if _shown(table, seat) != expected:
			problems.append(
				(
					"%s: seat %d reads %d, not %d (it read %d)"
					% [at, seat, _shown(table, seat), expected, was[seat - 1]]
				)
			)
	if event.debuff == "levy" and event.value != Seats.PLAYER:
		if _shown(table, event.value) <= int(was[event.value - 1]):
			problems.append("%s: the seat Levy's cards go to has not risen" % at)


## As each event plays: a move's cards leave the lists of those not yet shown arriving, a
## given card joins those that must not show again, and the kitty is in a landlord
## player's hand before the first move.
## lists holds the cards still to come, those gone and the kitty's, in that order.
func _heard(
	event: RunEvent,
	fan: Array[int],
	lists: Array[Array],
	seen: Dictionary[String, bool],
	where: String,
	problems: PackedStringArray
) -> void:
	if event.type == RunEvent.Type.ROUND:
		if event.round_event.type == RoundEvent.Type.KITTY_TAKEN:
			seen["kitty"] = true
			seen["yours"] = event.round_event.seat == Seats.PLAYER
			lists[2].assign(event.round_event.card_ids)
		return
	if event.type != RunEvent.Type.CARDS_PASSED:
		return
	if not seen["kitty"]:
		problems.append("%s: a move played before the kitty" % where)
	if seen["yours"] and not seen["moved"]:
		for card_id: int in lists[2]:
			if not fan.has(card_id) and not event.listed().has(card_id):
				problems.append("%s: kitty card %d not in the hand at the move" % [where, card_id])
	seen["moved"] = true
	for card_id: int in event.listed():
		lists[0].erase(card_id)
		if event.seat == Seats.PLAYER:
			lists[1].append(card_id)


## Every note of the player's moves stood its hold, and there was one for each.
func _check_stood(
	stood: Dictionary[String, float],
	beats: DebuffMoments,
	where: String,
	problems: PackedStringArray
) -> void:
	if stood.size() < 2:
		problems.append("%s: %d notes stood, %d said" % [where, stood.size(), beats.notes_said])
	for text: String in stood:
		if stood[text] < UiMotion.PRESETS.debuff_note_hold - CLOCK_SLACK:
			problems.append("%s: the note %s stood %.3f s" % [where, text, stood[text]])


## The card IDs shown in the fan now.
func _fan(table: TableScreen) -> Array[int]:
	var ids: Array[int] = []
	for view: CardView in table.hand_view.views():
		if view.visible and view.modulate.a > 0.01:
			ids.append(view.card_id)
	return ids
