extends WalkBase
## The playtest's --demo walk: plays the demo through its real UI like a person would, for the
## requested number of rounds, then every ending and one full run. It clicks the visible part of
## each card, presses Play, Pass, Call and the store's buttons, takes a frame at each round's
## first turn and every few turns, and hands each screen's own frames to that screen's walk
## (table, shops, debuffs, file, wild ranks, marks, deal, plot swap).

const Table := preload("res://tools/playtest_table.gd")
const Store := preload("res://tools/playtest_store.gd")
const Market := preload("res://tools/playtest_market.gd")
const Debuffs := preload("res://tools/playtest_debuffs.gd")
const RunEnd := preload("res://tools/playtest_run_end.gd")
const Marks := preload("res://tools/playtest_marks.gd")
const FileWalk := preload("res://tools/playtest_file.gd")
const Wild := preload("res://tools/playtest_wild.gd")
const Deal := preload("res://tools/playtest_deal.gd")
const Swap := preload("res://tools/playtest_swap.gd")
const SHOT_EVERY: int = 5
## Player turn in a round at which the full ledger page is photographed.
const LEDGER_FULL_AT: int = 6
const STEP_FRAMES: int = 4
## Most steps the walk may spend on one non-table page before it counts as stuck.
const STUCK_STEPS: int = 40
## Most steps the whole walk may take before it fails as never ending.
const WALK_STEPS: int = 3000
## Clock position (0 to 1) at which the title's name is held while pressed.
const TITLE_PRESSED: float = 0.5
## What the controller can be awaiting: the bid, a swap, a play, the need claim, the opening
## before the first play, and a villager's play being searched. Values match the controller's.
const AWAIT_BID: int = 1
const AWAIT_SWAP: int = 2
const AWAIT_PLAY: int = 3
const AWAIT_NEED: int = 4
const AWAIT_OPENING: int = 9
const AWAIT_SEARCH: int = 10

var _rounds_wanted: int
var _rounds_seen: int = 0
var _turns_in_round: int = 0
var _clicks: int = 0
## The page the walk is on and the number of steps spent there, for `_stuck()`.
var _stood_on: String = ""
var _stood_steps: int = 0
var _driver: Object
var _toured: bool = false
var _ledger_shot: bool = false
var _resumed: bool = false
var _campaign_used: bool = false
var _opening_shot: bool = false
var _opening_granted: bool = false
var _debuffs_shot: bool = false
var _marks_table_shot: bool = false
## True from the state store's exchange until the table has shown the deck sheet.
var _deck_table_due: bool = false
var _deck_table_shown: bool = false
var _table: Table = Table.new()
var _store: Store = Store.new()
var _market: Market = Market.new()
var _debuffs: Debuffs = Debuffs.new()
var _run_end: RunEnd = RunEnd.new()
var _marks: Marks = Marks.new()
var _file: FileWalk = FileWalk.new()
var _wild: Wild = Wild.new()
var _deal: Deal = Deal.new()
var _swap: Swap = Swap.new()


## Starts the demo with its saves in `folder` and walks it. Every run begun from run setup uses
## `seed_value`.
func run(folder: String, rounds: int, seed_value: int) -> void:
	_rounds_wanted = rounds
	var saves: Node = tree.root.get_node("Saves")
	saves.call("use_run_path", folder + WalkProfile.RUN_FILE)
	# Loaded at run time: the app uses autoloads, which a --script tool cannot see when compiling.
	app = (load("res://ui/main.tscn") as PackedScene).instantiate()
	app.set("demo", true)
	app.set("fixed_seed", seed_value)
	tree.root.add_child(app)
	var script: GDScript = load("res://tests/support/controller_script.gd")
	_driver = script.new()
	await _frames(20)
	await _first_launch()
	await _shot(ScreenId.TITLE)
	await _collection_frames()
	await _click_button_with_text(tr("title.new_run"))
	await _frames(30)
	await _shot(ScreenId.RUN_SETUP)
	await _click_button_with_text(tr("setup.start"))
	await _frames(30)
	await _shot(ScreenId.SET_INTRO)
	await _slogan_frame()
	await _click_button_with_text(tr("intro.begin"))
	var guard: int = 0
	while _rounds_seen <= _rounds_wanted and guard < WALK_STEPS:
		guard += 1
		await _frames(STEP_FRAMES)
		if _stuck():
			return
		await _step()
	await _run_end.endings()
	await _run_end.full_run(_file, _wild)
	# Headless, frames outrun the table's animations and the steps run out first, so only a
	# walk with a display fails for it.
	if guard >= WALK_STEPS and _rounds_seen <= _rounds_wanted and not headless:
		_fail("the walk ran out of steps after %d rounds" % _rounds_seen)
	print("rounds=%d clicks=%d misclicks=%d shots=%d" % [_rounds_seen, _clicks, misses, shots])


## Passes the pages a first launch shows before the title: the content note, the surname page
## (the default is accepted) and the arrival, which the demo skips.
func _first_launch() -> void:
	if _screen_id() == ScreenId.CONTENT_NOTE:
		await _shot(ScreenId.CONTENT_NOTE)
		await _click_button_with_text(tr("note.continue"))
		await _frames(20)
	if _screen_id() == ScreenId.SURNAME:
		await _press(_current().call("confirm_button"))
		# The page moves on once the stamp is back on its pad.
		await _until(func() -> bool: return _screen_id() != ScreenId.SURNAME)
		await _frames(20)
	if _screen_id() == ScreenId.ARRIVAL:
		await _click_button_with_text(tr("tutorial.skip"))
		var confirm: Object = _current().call("confirm")
		await _press(confirm.call("skip_button"))
		await _frames(20)


func _step() -> void:
	match _screen_id():
		ScreenId.TABLE:
			await _table_step()
		ScreenId.SET_SUMMARY:
			await _shot(ScreenId.SET_SUMMARY)
			await _click_first_button()
		ScreenId.STORE:
			await _store.visit(_marks, _file, _wild, _market)
			if _store.exchanged and not _deck_table_shown:
				_deck_table_due = true
		ScreenId.SET_INTRO:
			await _shot(ScreenId.SET_INTRO)
			await _click_button_with_text(tr("intro.begin"))
		ScreenId.YEAR_SUMMARY:
			await _shot(ScreenId.YEAR_SUMMARY)
			await _click_first_button()
		ScreenId.DEMO_COMPLETE:
			await _shot(ScreenId.DEMO_COMPLETE)
			_rounds_seen = _rounds_wanted + 1


func _table_step() -> void:
	var table: Node = _current()
	if await _let_result_go():
		return
	if not _idle():
		return
	var actions: Object = table.get("actions")
	match int(_controller().call("awaiting")):
		AWAIT_BID:
			await _bid(table)
		AWAIT_NEED:
			var need_panel: Node = table.get("need_panel")
			await _press(member(need_panel, "more"))
			await _frames(6)
			await _shot("round%d_need" % _rounds_seen)
			await _press(need_panel.call("declare_button"))
			await _table.dice_frames(table, _rounds_seen)
			await _shot("round%d_audit" % _rounds_seen)
		AWAIT_SWAP:
			await _swap.answer(table, _rounds_seen)
		AWAIT_PLAY:
			await _play_turn(table)
		AWAIT_OPENING:
			# The opening before the first play, when a held Campaign can be used.
			if not _opening_shot:
				_opening_shot = true
				await _shot("round%d_opening" % _rounds_seen)
			await _press(actions.get("play_on"))
		AWAIT_SEARCH:
			# A villager's play is being searched; there is nothing to press, so the walk waits.
			pass


## Handles a round's bid: grants on the first round, leave-and-continue on the third, the
## sandbox frames on the second, and a decline otherwise.
func _bid(table: Node) -> void:
	_rounds_seen += 1
	_turns_in_round = 0
	if not _opening_granted:
		_grant_opening()
	await _shot("round%d_bid" % _rounds_seen)
	if _rounds_seen == 1:
		await _shot("table_bid")
	if _rounds_seen == 3 and not _resumed:
		_resumed = true
		await _table.leave_and_continue(table)
		return
	if _rounds_seen == 2 and not _debuffs_shot:
		_debuffs_shot = true
		await _debuffs.beats(_driver)
		await _debuffs.rules()
		await _wild.table(_driver)
		await _file.table()
		await _deal.table()
		return
	var actions: Object = table.get("actions")
	await _press(actions.get("decline"))
	if _rounds_seen <= 2:
		await _frames(5)
		await _shot("round%d_bid_stamps" % _rounds_seen)


func _play_turn(table: Node) -> void:
	_turns_in_round += 1
	if _turns_in_round == 1 or _turns_in_round % SHOT_EVERY == 0:
		await _shot("round%d_turn%d" % [_rounds_seen, _turns_in_round])
		_check_unlit(table)
	if _turns_in_round == LEDGER_FULL_AT and not _ledger_shot:
		# Far enough into a round that the ledger page holds every play it can show.
		_ledger_shot = true
		await _shot("table_ledger_full")
	var turn_label: String = "round %d turn %d" % [_rounds_seen, _turns_in_round]
	_table.check_fan(table, turn_label)
	if _rounds_seen >= 2 and not _marks_table_shot:
		_marks_table_shot = true
		await _marks.table()
	if _deck_table_due:
		_deck_table_due = false
		_deck_table_shown = true
		await _marks.table_deck()
	if not _toured:
		_toured = true
		await _table.tour(table)
	if not _table.hint_shot:
		await _table.hint_cards_frame(table, turn_label)
	if _store.campaign_bought and not _campaign_used:
		_campaign_used = true
		await _table.campaign_turn(table)
		return
	var controller: Object = _controller()
	var ids: Array[int] = _driver.call("choose_play", controller)
	var actions: Object = table.get("actions")
	if ids.is_empty():
		await _press(actions.get("pass_turn"))
		return
	var hand: Object = app.get("hand")
	for card_id: int in ids:
		await _click_card(table, card_id)
		_clicks += 1
		if not hand.call("is_selected", card_id):
			_misclick("%s card %d" % [turn_label, card_id])
	await _frames(2)
	var play: Button = actions.get("play")
	if play.disabled:
		var reading: Label = actions.get("reading")
		print("PLAY DISABLED %s: %s" % [turn_label, reading.text])
		for card_id: int in ids:
			hand.call("set_selected", card_id, true)
	await _press(play)


## Checks that no action bar button glows at the start of the player's turn, including the one
## last pressed with the pointer, unless the walk's last input was a key.
func _check_unlit(table: Node) -> void:
	if keyed:
		return
	var actions: Object = table.get("actions")
	for action_name: String in ["play", "pass_turn", "sit_out", "hint", "sort", "rules"]:
		var button: Control = actions.get(action_name)
		var glow: Object = button.call("glow")
		if button.is_visible_in_tree() and bool(glow.call("lit")):
			_fail(
				(
					"LIT AT TURN START %s round %d turn %d"
					% [action_name, _rounds_seen, _turns_in_round]
				)
			)


## Returns true when the walk has been on one non-table page for more steps than any page needs,
## for example because a button is off screen. Reports a misclick so the walk fails at once.
func _stuck() -> bool:
	var screen_id: String = _screen_id()
	if screen_id != _stood_on or screen_id == ScreenId.TABLE:
		_stood_on = screen_id
		_stood_steps = 0
		return false
	_stood_steps += 1
	if _stood_steps <= STUCK_STEPS:
		return false
	_misclick("stuck on %s after %d steps" % [screen_id, _stood_steps])
	return true


## Gives the player Mutual Aid at the run's first bid, in the state and the Set's record, so the
## opening before the first play occurs the first time the player is a peasant and still
## replays. The walk always declines the bid, so the player is a peasant every round.
func _grant_opening() -> void:
	_opening_granted = true
	var loop: RunLoop = _loop()
	if loop.state.round_index != 0 or not loop.record.commands.is_empty():
		return
	loop.state.inventory.consumables.append("mutual_aid")
	var inventory: Dictionary = loop.record.checkpoint["inventory"]
	var held: Array = inventory["consumables"]
	held.append("mutual_aid")
	# The plot too, so every round of the walk offers the swap.
	_swap.grant(loop)


## Takes frames of the collection from the title: both grids, then scrolled to the last card by
## focus, as with a gamepad.
func _collection_frames() -> void:
	await _click_button_with_text(tr("title.collection"))
	await _frames(30)
	await _shot(ScreenId.COLLECTION)
	await _tally_clerk_frame()
	var entries: Array = _current().call("entries")
	if not entries.is_empty():
		var last: Control = entries[-1]
		last.grab_focus()
		await _frames(10)
		await _shot("collection_scrolled")
	await _click_button_with_text(tr("coll.back"))
	await _frames(20)
	await _title_pressing_frame()


## Takes a frame of the Tally Clerk's card at tier 0, scrolled fully into view, then restores
## the list's scroll position.
func _tally_clerk_frame() -> void:
	var screen: Node = _current()
	var clerk_name: String = tr("modifier.the_tally_clerk.name")
	var card: Control = null
	for entry: Control in screen.call("entries"):
		if entry.accessibility_name == clerk_name:
			card = entry
	if card == null:
		_fail("NO TALLY CLERK CARD IN THE COLLECTION")
		return
	var scroll: ScrollContainer = screen.call("scroll")
	var previous_scroll: int = scroll.scroll_vertical
	scroll.ensure_control_visible(card)
	await _frames(10)
	_expect(scroll.get_global_rect().encloses(card.get_global_rect()), "TALLY CLERK CUT OFF")
	await _shot("collection_tally_clerk")
	scroll.scroll_vertical = previous_scroll
	await _frames(10)


## Takes a frame of the title's name part way through its press animation, with its clock held,
## because a slow renderer finishes the real animation before drawing a frame. Skipped with
## reduced motion, where the name is never pressed.
func _title_pressing_frame() -> void:
	var screen: Node = _current()
	if options.has(DisplayFlags.REDUCED_MOTION) or not screen.has_method("word"):
		return
	var word: Object = screen.call("word")
	await tree.create_timer(SETTLE_SECONDS).timeout
	var full_seconds: float = word.call("seconds")
	word.set("clock", full_seconds * TITLE_PRESSED)
	await _snap("title_pressing")
	word.set("clock", full_seconds)


## Takes a frame of the Set intro with a Slogan of the Week naming Pairs on its ladder, set in
## the run state and removed again before the Set begins.
func _slogan_frame() -> void:
	var loop: RunLoop = _loop()
	var ladder: Array[String] = loop.state.debuff_ladder.duplicate()
	var slogan: int = loop.state.slogan_type
	loop.state.debuff_ladder[1] = "slogan_of_the_week"
	loop.state.slogan_type = Pattern.Type.PAIR
	app.call("show_screen", ScreenId.SET_INTRO, true)
	await _shot("set_intro_slogan")
	loop.state.debuff_ladder = ladder
	loop.state.slogan_type = slogan
	app.call("show_screen", ScreenId.SET_INTRO, true)
	await _frames(20)
