extends GdUnitTestSuite
## Written decisions: every unscripted villager's plays are written to the run record and a
## resume replays them without asking the ranker. A written play that no longer fits fails the
## resume, and a record from before every villager was ranked falls back to its checkpoint.

const SEED: int = 3007
## Player turns played before a save is taken, and after it.
const TURNS: int = 12

static var _dir: String = TestFolder.of("test_searched")

## Searcher calls, and those that played something other than the policy's play.
var _calls: int = 0
var _overturned: int = 0
## Searcher calls made by the command a save is taken inside.
var _asked: int = 0


func before_test() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	_calls = 0
	_overturned = 0


func after_test() -> void:
	SaveService.for_run(_dir + "run.json").delete()


## Seat 1 is Expert and seat 2 Hard.
func _configs() -> Array[BotConfig]:
	return [
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.MEDIUM),
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT, SEED),
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD),
	]


## A ranker that plays the first legal move the policy would not, so a replay that decided
## again would not land where the run did.
func _overturn(
	view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig
) -> BotPlay:
	_calls += 1
	var policy: Pattern = Bot.decide_play(view, legal, table, config, BotBudget.unlimited()).pattern
	for move: Pattern in legal:
		if not move.equals(policy):
			_overturned += 1
			return BotPlay.new(move, BotRationale.Code.SEARCHED)
	return BotPlay.new(policy, BotRationale.Code.SEARCHED)


func _loop(searcher: Callable, turns: int) -> RunLoop:
	var loop: RunLoop = RunLoop.new(RunState.new(SEED), _configs(), SetConfig.new())
	loop.decisions.searcher = searcher
	loop.start_set()
	_act(loop, turns)
	return loop


func _act(loop: RunLoop, turns: int) -> void:
	var script: RunScript = RunScript.new()
	for _turn: int in turns:
		if not script.act(loop):
			return


## The record as a load reads it back: written as JSON, migrated and validated.
func _through_disk(data: Dictionary, version: int = SaveService.SCHEMA_VERSION) -> Dictionary:
	var file: FileAccess = FileAccess.open(_dir + "run.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": version, "data": data}))
	file.close()
	var loaded: SaveLoad = SaveService.for_run(_dir + "run.json").load_save()
	assert_int(loaded.status).is_equal(SaveLoad.Status.OK)
	return loaded.data


func _resume(data: Dictionary, searcher: Callable = Callable()) -> RunLoop:
	return RunRecord.resume(
		data,
		_configs(),
		SetConfig.new(),
		RunDefaults.PARAMS,
		RunPools.DEBUFFS.debuffs,
		RunDefaults.METERS,
		searcher
	)


func _text(data: Dictionary) -> String:
	return JSON.stringify(data, "", true)


func test_a_run_writes_its_decisions_and_a_resume_replays_them() -> void:
	var loop: RunLoop = _loop(_overturn, TURNS)
	var made: int = _calls
	assert_int(made).is_greater(0)
	assert_int(_overturned).is_greater(0)
	var saved: Dictionary = _through_disk(loop.record.to_dict())
	assert_bool(saved[RunRecord.WRITTEN_KEY]).is_true()
	var written: Array = saved["decisions"]
	assert_int(written.size()).is_greater_equal(made)
	_calls = 0
	var resumed: RunLoop = _resume(saved, _overturn)
	assert_object(resumed).is_not_null()
	assert_int(_calls).is_equal(0)
	assert_int(resumed.awaiting()).is_equal(loop.awaiting())
	assert_str(_text(resumed.state.to_dict())).is_equal(_text(loop.state.to_dict()))
	# The replayed decisions stay in the new record, so a later save still holds them.
	assert_str(_text(resumed.record.to_dict())).is_equal(_text(loop.record.to_dict()))
	_act(resumed, TURNS)
	assert_int(_calls).is_greater(0)
	_act(loop, TURNS)
	assert_str(_text(resumed.state.to_dict())).is_equal(_text(loop.state.to_dict()))


func test_a_written_decision_that_no_longer_fits_fails_the_resume() -> void:
	var saved: Dictionary = _through_disk(_loop(_overturn, TURNS).record.to_dict())
	assert_object(_resume(saved)).is_not_null()
	var other_seat: Dictionary = saved.duplicate(true)
	var first: Dictionary = other_seat["decisions"][0]
	first["seat"] = 3 - int(first["seat"])
	var illegal: Dictionary = saved.duplicate(true)
	illegal["decisions"][0]["cards"] = [9999]
	# Emptied, the list ends long before the last command is replayed.
	var short: Dictionary = saved.duplicate(true)
	var fewer: Array = short["decisions"]
	fewer.clear()
	var left_over: Dictionary = saved.duplicate(true)
	var more: Array = left_over["decisions"]
	var last: Dictionary = more[-1]
	more.append(last.duplicate(true))
	var tampered: Dictionary = {
		"another seat": other_seat,
		"illegal cards": illegal,
		"runs out": short,
		"left over": left_over
	}
	for case: String in tampered:
		# Each keeps a shape a save may have: the replay refuses it, not the validator.
		(
			assert_bool(RunRecordCheck.is_valid(tampered[case]))
			. override_failure_message(case)
			. is_true()
		)
		assert_object(_resume(tampered[case])).override_failure_message(case).is_null()


## The game saves at every state move, and a save inside a command comes before the
## villagers that command sets playing. Such a save holds none of their plays, so the resume
## decides them with the ranker and lands where the run did.
func test_a_save_written_inside_its_last_command_goes_on_live() -> void:
	var loop: RunLoop = _loop(_overturn, TURNS)
	var saved: Dictionary = _saved_inside_a_command(loop)
	assert_int(_asked).is_greater(0)
	_calls = 0
	var resumed: RunLoop = _resume(saved, _overturn)
	assert_object(resumed).is_not_null()
	assert_int(_calls).is_equal(_asked)
	assert_int(resumed.awaiting()).is_equal(loop.awaiting())
	assert_str(_text(resumed.state.to_dict())).is_equal(_text(loop.state.to_dict()))
	assert_str(_text(resumed.record.to_dict())).is_equal(_text(loop.record.to_dict()))


## Plays on until a command sets a villager playing, and returns the record as a
## save made inside that command reads back, without the plays the command led to.
func _saved_inside_a_command(loop: RunLoop) -> Dictionary:
	var script: RunScript = RunScript.new()
	var was: int = loop.record.decisions.size()
	for _turn: int in 40:
		was = loop.record.decisions.size()
		var commands: int = loop.record.commands.size()
		var asked: int = _calls
		assert_bool(script.act(loop)).is_true()
		_asked = _calls - asked
		if _asked > 0 and loop.record.commands.size() == commands + 1:
			break
	var saved: Dictionary = _through_disk(loop.record.to_dict())
	var written: Array = saved["decisions"]
	written.resize(was)
	assert_bool(RunRecordCheck.is_valid(saved)).is_true()
	return saved


func test_written_decisions_of_the_wrong_shape_are_a_damaged_save() -> void:
	var record: RunRecord = RunRecord.new()
	record.mark(RunState.new(SEED))
	var empty: Array[int] = []
	record.decide(1, [5, 6])
	record.decide(2, empty)
	assert_bool(RunRecordCheck.is_valid(record.to_dict())).is_true()
	var wrong: Array = [
		["decisions", {}],
		["decisions", [{"seat": 0, "cards": []}]],
		["decisions", [{"seat": 3, "cards": []}]],
		["decisions", [{"seat": 1.5, "cards": []}]],
		["decisions", [{"seat": "1", "cards": []}]],
		["decisions", [{"seat": 1, "cards": {}}]],
		["decisions", [{"seat": 1, "cards": [-1]}]],
		["decisions", [{"seat": 1, "cards": [2.5]}]],
		["decisions", [{"seat": 1}]],
		["decisions", [{"seat": 1, "cards": [], "pattern": 2}]],
		["decisions", [7]],
		[RunRecord.WRITTEN_KEY, "yes"],
		[RunRecord.WRITTEN_KEY, false],
	]
	for change: Array in wrong:
		var data: Dictionary = record.to_dict()
		data[change[0]] = change[1]
		assert_bool(RunRecordCheck.is_valid(data)).override_failure_message(str(change)).is_false()
	var unmarked: Dictionary = record.to_dict()
	unmarked.erase(RunRecord.WRITTEN_KEY)
	assert_bool(RunRecordCheck.is_valid(unmarked)).is_false()
	var none_written: Dictionary = RunRecordMigrations.migrate_from_12(record.to_dict())
	assert_bool(RunRecordCheck.is_valid(none_written)).is_true()


## A schema 12 save replays its villagers by their tiers' policy plays without asking the
## ranker, and the resumed record writes every decision from there.
func test_a_schema_12_save_replays_by_the_policy_plays() -> void:
	var loop: RunLoop = _loop(Callable(), TURNS)
	assert_int(loop.record.decisions.size()).is_greater(0)
	var old: Dictionary = loop.record.to_dict()
	old.erase("decisions")
	old.erase(RunRecord.WRITTEN_KEY)
	var migrated: Dictionary = _through_disk(old, 12)
	assert_bool(migrated[RunRecord.WRITTEN_KEY]).is_false()
	assert_array(migrated["decisions"]).is_empty()
	var resumed: RunLoop = _resume(migrated, _overturn)
	assert_object(resumed).is_not_null()
	assert_int(_calls).is_equal(0)
	assert_str(_text(resumed.state.to_dict())).is_equal(_text(loop.state.to_dict()))
	assert_str(_text(resumed.record.to_dict())).is_equal(_text(loop.record.to_dict()))


func test_every_villager_writes_its_decisions() -> void:
	var loop: RunLoop = _loop(_overturn, TURNS)
	var seats: Dictionary[int, bool] = {}
	for decision: Dictionary in loop.record.decisions:
		seats[int(decision["seat"])] = true
	assert_array(seats.keys()).contains_exactly_in_any_order([1, 2])


func test_only_a_scripted_seat_is_never_written() -> void:
	for tier: int in BotConfig.Tier.values():
		var config: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, tier as BotConfig.Tier)
		assert_bool(SearchedDecisions.writes(config)).is_true()
	# The arrival scripts every villager seat, an Expert one too.
	var configs: Array[BotConfig] = _configs()
	RunTutorial.new(RunTutorial.SCRIPT, configs)
	assert_bool(SearchedDecisions.writes(configs[1])).is_false()


## A record written when only the Expert seat's plays were written runs out of plays at the
## first Hard decision, so its replay fails; reduced to its checkpoint, as the controller
## reduces it, it resumes and its villagers decide again.
func test_a_record_of_expert_decisions_alone_falls_back_to_its_checkpoint() -> void:
	var saved: Dictionary = _through_disk(_loop(_overturn, TURNS).record.to_dict())
	var expert_only: Dictionary = saved.duplicate(true)
	var kept: Array = []
	for decision: Dictionary in expert_only["decisions"]:
		if int(decision["seat"]) == 1:
			kept.append(decision)
	expert_only["decisions"] = kept
	assert_bool(RunRecordCheck.is_valid(expert_only)).is_true()
	assert_object(_resume(expert_only, _overturn)).is_null()
	_calls = 0
	var fallback: RunLoop = _resume(ContentStamp.at_checkpoint(expert_only), _overturn)
	assert_object(fallback).is_not_null()
	var commands: Array = saved["commands"]
	assert_int(fallback.record.commands.size()).is_less(commands.size())


func test_the_live_game_and_the_harness_both_rank_and_only_the_game_waits() -> void:
	var live: RunController = auto_free(RunController.new())
	live.start_run(SEED, RunScript.bots(), SetConfig.new())
	var live_loop: RunLoop = live.run_loop()
	assert_bool(live_loop.decisions.searcher.is_valid()).is_true()
	assert_bool(live_loop.decisions.answered_outside).is_true()
	var driver: BalanceDriver = BalanceDriver.new(BalanceDriver.strategy_named("collective"))
	var harness: RunController = auto_free(driver.new_controller())
	harness.start_run(SEED, RunScript.bots(), SetConfig.new())
	var harness_loop: RunLoop = harness.run_loop()
	assert_bool(harness_loop.decisions.searcher.is_valid()).is_true()
	assert_bool(harness_loop.decisions.answered_outside).is_false()
