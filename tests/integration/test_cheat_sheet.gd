extends GdUnitTestSuite
## The open rules card follows the run within the same frame: at every run event,
## before any frame is drawn, its rank order and active rules match the controller's.

## A seed whose first Set reaches Criticism Meeting in round 3, so the order changes.
const SEED: int = 3
const RANK_DEBUFF: String = "criticism_meeting"

var _app: App
var _sheet: CheatSheet
var _mismatches: PackedStringArray = []
var _orders_seen: Dictionary[String, bool] = {}
var _saw_debuff_listed: bool = false


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Saves.run_service().delete()


func test_the_open_sheet_matches_the_run_at_every_event() -> void:
	# Put in force from round 2 by hand, in a Quota no one meets, so every round plays.
	_app.controller.start_run(SEED, RunScript.bots(), DebuffScript.hard_sets())
	var loop: RunLoop = _app.controller.run_loop()
	loop.state.debuff_ladder.assign(["", RANK_DEBUFF, "", ""])
	assert_array(_app.controller.items.ladder()).contains([RANK_DEBUFF])
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	_sheet = table.cheat_sheet
	_sheet.toggle(_app.controller)
	# Connected after the sheet, so this runs once the sheet has redrawn for the event.
	_app.controller.event_emitted.connect(_check)
	var driver: ControllerScript = ControllerScript.new()
	for _turn: int in 600:
		if _app.switcher.current_id() != ScreenId.TABLE:
			break
		table.skip_events()
		if _app.switcher.current_id() != ScreenId.TABLE:
			break
		_press(table, driver)
		await await_idle_frame()
	_app.controller.event_emitted.disconnect(_check)
	assert_array(_mismatches).is_empty()
	assert_int(_orders_seen.size()).is_greater(1)
	assert_bool(_saw_debuff_listed).is_true()


func _check(_event: RunEvent) -> void:
	if not _sheet.visible or _app.controller.table.seat_view() == null:
		return
	var expected: String = _expected_order()
	if _sheet.rank_order_text() != expected:
		_mismatches.append("%s != %s" % [_sheet.rank_order_text(), expected])
	_orders_seen[expected] = true
	var active: String = _sheet.active_text()
	for modifier_id: String in _app.controller.items.active_modifier_ids():
		if not active.contains(tr("modifier.%s.name" % modifier_id)):
			_mismatches.append("missing %s" % modifier_id)
		if modifier_id == RANK_DEBUFF:
			_saw_debuff_listed = true


## The rank order from the controller's own map, built apart from the sheet.
func _expected_order() -> String:
	var rank_map: PackedByteArray = _app.controller.table.player_table().rank_map
	var ranks: Array[int] = []
	for rank: int in Ranks.COUNT:
		ranks.append(rank)
	ranks.sort_custom(func(a: int, b: int) -> bool: return rank_map[a] < rank_map[b])
	var glyphs: PackedStringArray = []
	for rank: int in ranks:
		glyphs.append(tr(CardView.RANK_KEYS[rank]))
	# The top two ranks are held together, so the top one never stands alone on a line.
	var top: String = glyphs[glyphs.size() - 1]
	glyphs.resize(glyphs.size() - 1)
	var order: String = " < ".join(glyphs) + "\u00a0<\u00a0" + top
	return tr("cheat.order").format({"order": order})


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
