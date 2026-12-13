extends WalkBase
## Playtest frames of the debuffs at the table, each in a sandbox restored afterwards: every
## table beat, then the rules slip under the right seat.

## Rounds the Night Shift sandbox's Quota may run, so the refusal comes up.
const NIGHT_SHIFT_ROUNDS: int = 12
## Value of `awaiting()` while the bid is the player's.
const AWAIT_BID: int = 1
const BEATS: Array[String] = [
	"levy", "redistribution", "confiscation", "glass_walls", "plot_seized", "night_shift"
]


## Plays each debuff's table beat at a round's bid. The debuff is forced for the rest of the
## Quota, with any Cadres or plot cards it needs, in a Quota nobody can meet so the sandbox
## lasts as long as the beat needs. The bid is declined so the round starts and the beat
## plays; then the earlier save is written back and resumed. `driver` plays the player's
## turns where a beat needs them.
func beats(driver: Object) -> void:
	for debuff_id: String in BEATS:
		var loop: RunLoop = _loop()
		var snapshot: Dictionary = loop.record.to_dict()
		loop.state.inventory.plot.clear()
		if debuff_id == "confiscation":
			loop.state.inventory.cadres.assign(["ration_coupon", "red_banner"])
		if debuff_id == "plot_seized":
			for index: int in 2:
				var card: CardInstance = CardInstance.new(
					loop.state.take_plot_id(), Ranks.KING - index, index, CardInstance.Origin.PLOT
				)
				loop.state.inventory.plot.append(card)
		var params: SetParams = SetConfig.DEFAULT_PARAMS.duplicate()
		params.targets = params.targets.duplicate()
		params.targets.fill(1e9)
		if debuff_id == "night_shift":
			# Night Shift needs a round where the player's first chance to pass faces a play
			# they can beat; a long Quota makes one likely.
			params.max_rounds = NIGHT_SHIFT_ROUNDS
			while loop.state.debuff_ladder.size() < NIGHT_SHIFT_ROUNDS:
				loop.state.debuff_ladder.append(RunState.NO_DEBUFF)
		assign(loop, "_sets", SetConfig.new(params))
		_force_debuff(loop, debuff_id)
		await _beat(debuff_id, driver)
		await _restore(snapshot)


## Captures the rules slip under the right seat in a sandbox restored afterwards: first with
## one short debuff in force, which it shows in full, then with the three longest, which it
## names at most text sizes, each with a play on the trick.
func rules() -> void:
	var cases: Dictionary[String, Array] = {
		"table_rules_one": ["", "straightened_lines", "", ""],
		"table_rules_worst": ["", "plot_seized", "night_shift", "criticism_meeting"],
	}
	for frame: String in cases:
		var loop: RunLoop = _loop()
		var snapshot: Dictionary = loop.record.to_dict()
		var ladder: Array[String] = []
		ladder.assign(cases[frame])
		loop.state.debuff_ladder.assign(ladder)
		loop.state.round_index = ladder.size() - 1
		var table: Node = app.call("show_screen", ScreenId.TABLE, true)
		await _frames(30)
		var held: Array = view(_controller(), ScreenId.TABLE).call("player_cards")
		var play: Array[CardInstance] = []
		for card: CardInstance in held.slice(0, 3):
			play.append(card)
		var pile: Node = member(table, "pile")
		pile.call("show_play", play, Vector2(790, 200))
		await _shot(frame)
		await _restore(snapshot)


## Puts a debuff in force from the current round to the Quota's end. A Set's first round is
## always clean, so a sandbox that starts in round 1 moves to round 2, where the table shows
## the debuff, its note, its beat and, under reduced motion, its still frame. The earlier
## save restores the round.
func _force_debuff(loop: RunLoop, debuff_id: String) -> void:
	loop.state.round_index = maxi(loop.state.round_index, 1)
	loop.state.debuff_ladder[loop.state.round_index] = debuff_id
	invoke(loop, "rebuild_modifiers")


func _beat(debuff_id: String, driver: Object) -> void:
	var controller: Object = _controller()
	if debuff_id == "confiscation":
		await _until(_struck_on_board)
		if not _struck_on_board():
			_fail("NO CONFISCATION MARK")
		await _snap("table_confiscation_0")
		await _shot("table_confiscation")
		return
	var before: Array[int] = _beats_now()
	var notes_before: Array[int] = _notes_now()
	await _decline_bids(controller, debuff_id)
	match debuff_id:
		"levy", "redistribution":
			# Capture each of the player's two notes once it is at rest with its cards landed,
			# with or without motion.
			for note: int in 2:
				if not await _until(_note_at_rest.bind(notes_before, note + 1)):
					_fail("NO NOTE %s %d" % [debuff_id, note])
					return
				await _snap("table_%s_%d" % [debuff_id, note])
		"plot_seized":
			if not await _until(_beat_counted.bind(before)):
				_fail("NO BEAT %s" % debuff_id)
				return
			for frame: int in 3:
				await _snap("table_%s_%d" % [debuff_id, frame])
		"glass_walls":
			await _until(_idle)
			await _shot("table_glass_walls")
		"night_shift":
			await _night_shift_frame(controller, driver)


## Declines every bid put to the player until the round is in play, each once the bid bar
## shows. Waits are in real seconds.
func _decline_bids(controller: Object, debuff_id: String) -> void:
	var deadline: int = Time.get_ticks_msec() + int(WAIT_SECONDS * 1000.0)
	while int(controller.call("awaiting")) == AWAIT_BID and Time.get_ticks_msec() < deadline:
		await _until(_decline_ready.bind(controller))
		var actions: Object = _part("actions")
		if actions != null and int(controller.call("awaiting")) == AWAIT_BID:
			await _press(actions.get("decline"))
		await _frames(2)
	if int(controller.call("awaiting")) == AWAIT_BID:
		_misclick("bid not declined %s" % debuff_id)


## Returns true once the bid is no longer the player's, or its bar shows with the table at
## rest.
func _decline_ready(controller: Object) -> bool:
	if int(controller.call("awaiting")) != AWAIT_BID:
		return true
	var actions: Object = _part("actions")
	if actions == null or not _idle():
		return false
	var decline: Button = actions.get("decline")
	return decline != null and decline.is_visible_in_tree()


## Returns [instance ID of the table on screen, debuff beats it has played], or [0, 0] off
## the table.
func _beats_now() -> Array[int]:
	var beats_part: Object = _part("debuff_beats")
	if beats_part == null:
		return [0, 0]
	return [_current().get_instance_id(), int(beats_part.get("beats_played"))]


## Returns [instance ID of the table on screen, debuff notes it has shown], or [0, 0] off
## the table.
func _notes_now() -> Array[int]:
	var beats_part: Object = _part("debuff_beats")
	if beats_part == null:
		return [0, 0]
	return [_current().get_instance_id(), int(beats_part.get("notes_said"))]


## Returns true while the `wanted`-th note since `before` was taken is visible and no card
## is in flight.
func _note_at_rest(before: Array[int], wanted: int) -> bool:
	var current: Array[int] = _notes_now()
	if current[0] == 0:
		return false
	var new_notes: int = current[1] - (before[1] if current[0] == before[0] else 0)
	var beats_part: Object = _part("debuff_beats")
	var note: CanvasItem = beats_part.get("note")
	return new_notes == wanted and note.visible and not bool(beats_part.call("is_playing"))


## Returns true once a beat has played since `before` was taken, on that table or a new one.
## A beat counts when it starts, so one that has already ended is still seen.
func _beat_counted(before: Array[int]) -> bool:
	var current: Array[int] = _beats_now()
	if current[0] == 0:
		return false
	return current[1] > (before[1] if current[0] == before[0] else 0)


## Plays on, round after round, until the player's first chance to pass faces a play they
## can beat, then presses Pass and photographs the refusal. Table parts are looked up every
## turn because each round builds them anew.
func _night_shift_frame(controller: Object, driver: Object) -> void:
	for _turn: int in 400:
		await _until(_idle)
		if not str(view(controller, "table").call("pass_refusal")).is_empty():
			var actions: Object = _part("actions")
			if actions != null:
				await _press(actions.get("pass_turn"))
				await _shot("table_night_shift")
				return
		if not bool(driver.call("act", controller)):
			await _frames(5)
	_fail("NO NIGHT SHIFT REFUSAL")


## Returns true while a Cadre on the notice board is struck out for the round.
func _struck_on_board() -> bool:
	var board: Object = _part("board")
	if board == null:
		return false
	for index: int in int(board.call("slot_count")):
		if bool(board.call("is_struck", index)):
			return true
	return false
