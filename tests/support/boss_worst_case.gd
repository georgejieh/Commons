class_name BossWorstCase
extends RefCounted
## Picks the boss for the table's worst-case layout: the one whose debuff strip is tallest
## at the table's width, or with `named`, the one with the longest name.

const HANDICAP: String = "the_handicap"
## The most cards the Handicap sets aside.
const MOST_ASIDE: int = 3


## Sets the run's boss to the chosen one and returns its ID.
static func worst(app: App, suite: GdUnitTestSuite, named: bool) -> String:
	var loop: RunLoop = app.controller.run_loop()
	var state: RunState = loop.state
	var ids: Array[String] = []
	for boss: ModifierDef in RunPools.BOSSES.all():
		ids.append(boss.id)
	var chosen: String = ""
	if named:
		var length: Callable = func(id: String) -> int:
			return app.controller.texts.modifier_name(id).length()
		ids.sort_custom(func(a: String, b: String) -> bool: return length.call(a) > length.call(b))
		chosen = ids[0]
	else:
		chosen = await _tallest(app, suite, ids)
	_set_aside(app, chosen == HANDICAP)
	state.boss_id = chosen
	return chosen


static func _tallest(app: App, suite: GdUnitTestSuite, ids: Array[String]) -> String:
	var state: RunState = _loop(app).state
	var strip: DebuffStrip = DebuffStrip.new()
	app.add_child(strip)
	strip.size = Vector2(TableWorstCase.strip_width(), 0.0)
	state.debuff_ladder.assign(["", "", "", ""])
	var tallest: String = ""
	var height: float = -1.0
	for id: String in ids:
		state.boss_id = id
		_set_aside(app, id == HANDICAP)
		strip.show_debuffs(app.controller)
		await suite.await_idle_frame()
		if strip.get_combined_minimum_size().y > height:
			height = strip.get_combined_minimum_size().y
			tallest = id
	strip.queue_free()
	return tallest


## Sets aside the Handicap's most cards, those with the longest names, or none.
static func _set_aside(app: App, is_handicap: bool) -> void:
	var deal: DealResult = _loop(app).deal()
	deal.set_aside.clear()
	if not is_handicap:
		return
	var deck: Deck = Deck.new()
	var slots: Array[int] = []
	for slot: int in Deck.SIZE:
		slots.append(slot)
	var name_length: Callable = func(slot: int) -> int: return CardName.of(deck.card(slot)).length()
	slots.sort_custom(
		func(a: int, b: int) -> bool: return name_length.call(a) > name_length.call(b)
	)
	for index: int in MOST_ASIDE:
		deal.set_aside.append(deck.card(slots[index]))


static func _loop(app: App) -> RunLoop:
	return app.controller.run_loop()
