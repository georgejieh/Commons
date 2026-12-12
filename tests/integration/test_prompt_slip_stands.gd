extends GdUnitTestSuite
## The prompt's slip is on the table only while the player can do what it asks now (fix
## 15b): on their own turn to play or bid, and at the opening. Through a played round it is
## down while another seat plays, under a callout, through the scoring, the need, the dice,
## the audit slip and the round's close, and while the player sits out; it comes back with
## the player's turn. Its box never moves while it stands up or down.

const SEED: int = 4301
## Seeds tried for a turn where the player has nothing to play but a pass.
const SIT_SEEDS: Array[int] = [3, 5, 7, 11, 13, 17, 19, 23]
## The run's moments the player can act on, where the slip stands up.
const ASKS: Array[int] = [
	RunController.AWAIT_PLAY, RunController.AWAIT_BID, RunController.AWAIT_OPENING
]
## The moments the slip must be seen down through, each by name.
const DOWN: Array[String] = [
	"another seat", "callout", "score", "need", "dice", "audit", "round close"
]
const WAIT_SECONDS: float = 60.0
## The most commands the round takes before the test gives up on it.
const MOST_TURNS: int = 300

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value(UiMotion.SETTING, true)
	_app = AppKit.make(self)


func after_test() -> void:
	Settings.set_value(UiMotion.SETTING, false)
	Saves.run_service().delete()


## The moments of the table showing now, by name.
func _moments(table: TableScreen, closing: Array[bool]) -> Array[String]:
	var named: Array[String] = []
	var player: EventPlayer = table.player
	if not player.is_idle() and table.turn.seat != Seats.NONE:
		named.append("another seat")
	if table.moments.callout.is_showing():
		named.append("callout")
	if table.moments.sequence.is_running():
		named.append("score")
	if table.need_panel.visible:
		named.append("need")
	if table.moments.dice.is_showing():
		named.append("dice")
	if table.moments.slip.visible:
		named.append("audit")
	if closing[0]:
		named.append("round close")
	if table.sit_out.is_active():
		named.append("sitting out")
	return named


## Each frame: the slip is down through every moment showing, and up on the player's own
## turn with none showing.
func _sample(
	table: TableScreen, closing: Array[bool], seen: Dictionary[String, int], wrong: Array[String]
) -> void:
	var up: bool = table.actions.prompt_up()
	var named: Array[String] = _moments(table, closing)
	for moment: String in named:
		seen[moment] = seen.get(moment, 0) + 1
		if up and not wrong.has(moment):
			wrong.append(moment)
	var asks: bool = table.player.is_idle() and _app.controller.awaiting() in ASKS
	if asks and named.is_empty():
		seen["own turn"] = seen.get("own turn", 0) + 1
		if not up and not wrong.has("own turn"):
			wrong.append("own turn")


## The round's close runs from its end to the next deal.
func _follow_close(event: RunEvent, closing: Array[bool]) -> void:
	if event.type == RunEvent.Type.ROUND:
		if event.round_event.type == RoundEvent.Type.ROUND_ENDED:
			closing[0] = true
	elif event.type in [RunEvent.Type.DEALT, RunEvent.Type.SET_STARTED, RunEvent.Type.SET_ENDED]:
		closing[0] = false


func test_the_slip_stands_only_on_the_players_own_turns() -> void:
	_app.new_run(SEED)
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var closing: Array[bool] = [false]
	var seen: Dictionary[String, int] = {}
	var wrong: Array[String] = []
	var watch: Callable = _sample.bind(table, closing, seen, wrong)
	get_tree().process_frame.connect(watch)
	table.player.played.connect(_follow_close.bind(closing))
	var driver: ControllerScript = ControllerScript.new()
	var rounds: int = 0
	for _turn: int in MOST_TURNS:
		await TestWait.at_table(
			self, table, table.player.is_idle, "the table's events", WAIT_SECONDS
		)
		await await_idle_frame()
		var awaiting: int = _app.controller.awaiting()
		if awaiting == RunController.AWAIT_NEED:
			rounds += 1
		if rounds >= 2 or awaiting == RunController.AWAIT_SET_OVER:
			break
		if not driver.act(_app.controller):
			break
	get_tree().process_frame.disconnect(watch)
	for moment: String in DOWN + ["own turn"]:
		(
			assert_int(seen.get(moment, 0))
			. override_failure_message("never seen: " + moment)
			. is_greater(0)
		)
	assert_array(wrong).override_failure_message("the slip stood wrong at %s" % [wrong]).is_empty()


## Sitting out, the slip is down until the turn is the player's again.
func test_the_slip_is_down_while_the_player_sits_out() -> void:
	var driver: ControllerScript = ControllerScript.new()
	var found: bool = false
	for seed_value: int in SIT_SEEDS:
		_app.new_run(seed_value)
		for _step: int in 400:
			var view: SeatView = _app.controller.table.seat_view()
			var following: bool = view != null and view.public.current_play != null
			var mine: bool = _app.controller.awaiting() == RunController.AWAIT_PLAY
			var table_now: RunTableView = _app.controller.table
			if mine and following and table_now.legal_moves().is_empty():
				found = table_now.pass_refusal().is_empty()
				if found:
					break
			if not driver.act(_app.controller):
				break
		if found:
			break
	assert_bool(found).is_true()
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	await TestWait.until(self, table.player.is_idle, "the table's events", WAIT_SECONDS)
	assert_bool(table.actions.prompt_up()).is_true()
	# Standing down and up again, the slip keeps its box, so nothing beside it moves.
	var box: Rect2 = table.actions.slip_rect()
	table.actions.show_prompt(false)
	assert_bool(table.actions.slip_rect().is_equal_approx(box)).is_true()
	table.actions.show_prompt(true)
	assert_bool(table.actions.slip_rect().is_equal_approx(box)).is_true()
	table.actions.sit_out.pressed.emit()
	assert_bool(table.sit_out.is_active()).is_true()
	assert_bool(table.actions.prompt_up()).is_false()
	await TestWait.until(
		self, func() -> bool: return not table.sit_out.is_active(), "the sit-out", WAIT_SECONDS
	)
	await TestWait.until(self, table.player.is_idle, "the table's events", WAIT_SECONDS)
	await await_idle_frame()
	var back: bool = _app.controller.awaiting() in ASKS
	assert_bool(table.actions.prompt_up()).is_equal(back)
