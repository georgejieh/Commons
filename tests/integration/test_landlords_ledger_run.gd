extends GdUnitTestSuite
## Landlord's Ledger through real rounds of a run, the player holding it: while the player
## is landlord, exactly the body cards of each play that the round's KITTY_TAKEN named are
## doubled, by their own Grain, and the play's total is that arithmetic; as a peasant
## nothing is. It holds with Struggle Session swapping a card into the kitty, with Levy
## and Redistribution moving kitty cards to a peasant, after a redeal, across rounds the
## player holds the seat in a row, and over a save resumed mid-round. Each doubling is
## logged as the Ledger's CADRE_FIRED for the Grain it added, after the play's score.

const LEDGER: String = "landlords_ledger"
const STEPS: int = 5000
const SEEDS: int = 8


## A run whose player holds the Ledger, in a Set no one can meet so every round plays, with
## no debuffs unless pool names them.
func _loop(seed_value: int, pool: Array[ModifierDef] = []) -> RunLoop:
	var state: RunState = RunState.new(seed_value)
	state.inventory.cadres.assign([LEDGER])
	var loop: RunLoop = RunLoop.new(
		state, RunScript.bots(), DebuffScript.hard_sets(), RunDefaults.PARAMS, pool
	)
	loop.start_set()
	return loop


## Plays the Set out: the player claims the seat at every chance, or, with after_redeal,
## only once the round has been dealt again, and else plays as RunScript does. check gets
## the loop the first time each round waits on the player to play or swap.
func _drive(loop: RunLoop, after_redeal: bool = false, check: Callable = Callable()) -> void:
	var script: RunScript = RunScript.new()
	var seen: int = -1
	for _step: int in STEPS:
		var waiting: RunLoop.Awaiting = loop.awaiting()
		if waiting == RunLoop.Awaiting.PLAYER_BID:
			loop.player_bid(not after_redeal or _redealt(loop))
			continue
		var playing: bool = waiting in [RunLoop.Awaiting.PLAYER_PLAY, RunLoop.Awaiting.PLAYER_SWAP]
		if playing and check.is_valid() and loop.state.round_index != seen:
			seen = loop.state.round_index
			check.call(loop)
		if not script.act(loop):
			return


## True when the round's last deal was a redeal.
static func _redealt(loop: RunLoop) -> bool:
	var events: Array[RunEvent] = loop.events()
	for index: int in range(events.size() - 1, 0, -1):
		if events[index].type == RunEvent.Type.DEALT:
			return events[index - 1].type == RunEvent.Type.REDEALT
	return false


## Checks one play: the Ledger doubled exactly the kitty body cards when the player played
## as landlord, by their own Grain, and nothing otherwise, and the score is that sum.
func _check_play(play: KittyPlay, loop: RunLoop) -> void:
	var paid: bool = play.seat == RunLoop.PLAYER and play.landlord == RunLoop.PLAYER
	var expected: Array[int] = []
	if paid:
		expected = play.kitty_body()
	assert_array(play.doubled()).contains_exactly_in_any_order(expected)
	var extra: float = play.kitty_grain() if paid else 0.0
	assert_float(play.doubled_grain()).is_equal_approx(extra, 1e-9)
	if play.seat != RunLoop.PLAYER:
		return
	var level: int = loop.state.hand_levels.level_of(play.pattern.type)
	var plain: ScoreBreakdown = Scorer.score_play(
		play.cards, play.pattern, level, RunLoop.PLAYER, paid, ModifierStack.new()
	)
	assert_float(play.scored.grain).is_equal_approx(plain.grain + extra, 1e-9)
	var total: float = (plain.grain + extra) * plain.rate * plain.zeal
	assert_float(play.scored.amount).is_equal_approx(total, 1e-6)


func _plays(loop: RunLoop) -> Array[KittyPlay]:
	return KittyPlay.read(loop.events())


func test_the_landlord_doubles_exactly_the_kitty_body_cards_and_a_peasant_nothing() -> void:
	var doubled: int = 0
	var as_peasant: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		_drive(loop)
		for play: KittyPlay in _plays(loop):
			_check_play(play, loop)
			if play.seat == RunLoop.PLAYER and play.landlord == RunLoop.PLAYER:
				doubled += play.doubled().size()
			elif play.seat == RunLoop.PLAYER:
				as_peasant += 1
	assert_int(doubled).is_greater(SEEDS)
	assert_int(as_peasant).is_greater(0)


func test_each_doubling_fires_the_ledger_for_the_grain_it_added() -> void:
	var fired: int = 0
	for seed_value: int in range(1, 5):
		var loop: RunLoop = _loop(seed_value)
		_drive(loop)
		for play: KittyPlay in _plays(loop):
			var added: float = play.doubled_grain()
			assert_int(play.fired).is_equal(roundi(added) if added > 0.0 else -1)
			if play.fired > 0:
				fired += 1
	assert_int(fired).is_greater(0)


func test_struggle_sessions_swap_is_the_kitty_the_ledger_doubles() -> void:
	var swapped: Array[int] = [0]
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		loop.state.boss_id = "struggle_session"
		var check: Callable = func(at: RunLoop) -> void:
			if at.state.landlord_seat != RunLoop.PLAYER or at.state.round_index < 2:
				return
			# Struggle Session put the player's highest card in the kitty before the bid,
			# so the kitty the player took holds a card at least as high as the rest.
			var kitty: Array[int] = []
			var top_kitty: int = -1
			for card: CardInstance in at.deal().kitty:
				kitty.append(card.id())
				top_kitty = maxi(top_kitty, card.base_rank())
			var top_rest: int = -1
			for card: CardInstance in at.player_cards():
				if not kitty.has(card.id()):
					top_rest = maxi(top_rest, card.base_rank())
			assert_int(top_kitty).is_greater_equal(top_rest)
			swapped[0] += 1
		_drive(loop, false, check)
		for play: KittyPlay in _plays(loop):
			_check_play(play, loop)
	assert_int(swapped[0]).is_greater(0)


func test_a_kitty_card_moved_to_a_peasant_scores_nothing_extra_there() -> void:
	for debuff_id: String in ["levy", "redistribution"]:
		var moved: int = 0
		for seed_value: int in range(1, SEEDS * 2 + 1):
			var loop: RunLoop = _loop(seed_value, DebuffScript.pool([debuff_id]))
			var ladder: Array[String] = []
			for _round: int in loop.sets().max_rounds():
				ladder.append(debuff_id)
			ladder[0] = RunState.NO_DEBUFF
			loop.state.debuff_ladder = ladder
			_drive(loop)
			for play: KittyPlay in _plays(loop):
				_check_play(play, loop)
				var foreign: bool = play.seat != play.landlord and play.landlord == RunLoop.PLAYER
				for card: CardInstance in play.cards:
					if foreign and play.kitty.has(card.id()):
						moved += 1
		assert_int(moved).is_greater(0)


func test_a_kitty_card_traded_away_and_back_still_doubles() -> void:
	var deal: DealResult = RoundScript.stacked_deal(
		["3456789TJQKA2345s", "3456789TJQKA2345b", "6789TJQKA2678TJQK"] as Array[String], "9A2"
	)
	var stack: ModifierStack = ModifierStack.new()
	stack.add(ResourceLoader.load("res://data/modifiers/%s.tres" % LEDGER), RunLoop.PLAYER)
	stack.run_on_deal(DealContext.new(RunLoop.PLAYER, deal, RandomStream.new(1)))
	var round_state: RoundState = RoundState.new(deal, RunLoop.PLAYER, SeatRules.new(stack))
	var ace: int = deal.kitty[1].id()
	var given: int = deal.hands[1].cards()[0].id()
	assert_int(round_state.trade(RunLoop.PLAYER, [ace], 1, [given])).is_equal(RoundState.Reason.OK)
	assert_int(round_state.trade(1, [ace], RunLoop.PLAYER, [given])).is_equal(RoundState.Reason.OK)
	var scoring: RoundScoring = RoundScoring.new(
		HandLevels.new(Scorer.DEFAULT_PARAMS.max_level), stack
	)
	scoring.start(RunLoop.PLAYER)
	assert_int(round_state.apply(RoundAction.new(RunLoop.PLAYER, [ace]))).is_equal(
		RoundState.Reason.OK
	)
	var played: RoundEvent = round_state.events()[-1]
	var total: float = scoring.score(played)
	var printed: float = float(Scorer.DEFAULT_PARAMS.card_grain[Ranks.ACE])
	assert_float(scoring.last_grain()).is_equal(printed * 2.0)
	assert_float(total).is_equal(scoring.last_grain() * scoring.last_rate() * scoring.last_zeal())


func test_after_a_redeal_the_new_kitty_doubles_and_the_old_one_does_not() -> void:
	var found: int = 0
	for seed_value: int in range(1, 41):
		var loop: RunLoop = _loop(seed_value)
		# The kitties of the deals each round threw away, by the round's place in the log.
		var thrown: Dictionary[int, Array] = {}
		var last_kitty: Array[int] = []
		var script: RunScript = RunScript.new()
		for _step: int in STEPS:
			if loop.awaiting() == RunLoop.Awaiting.PLAYER_BID:
				var now: Array[int] = _ids(loop.deal().kitty)
				if _redealt(loop) and now != last_kitty:
					var upcoming: int = _started(loop)
					if not thrown.has(upcoming):
						thrown[upcoming] = []
					thrown[upcoming].append_array(last_kitty)
				last_kitty = now
				loop.player_bid(_redealt(loop))
				continue
			if not script.act(loop):
				break
		var redealt: Array[int] = _redealt_rounds(loop)
		for play: KittyPlay in _plays(loop):
			_check_play(play, loop)
			if not redealt.has(play.round_number) or play.landlord != RunLoop.PLAYER:
				continue
			found += 1
			var old: Array = thrown.get(play.round_number, [])
			for card: CardInstance in play.cards:
				var old_only: bool = old.has(card.id()) and not play.kitty.has(card.id())
				if old_only:
					assert_bool(play.doubled().has(card.id())).is_false()
		if found >= 4:
			break
	assert_int(found).is_greater(0)


func test_two_rounds_held_in_a_row_double_each_rounds_own_kitty() -> void:
	var pairs: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		_drive(loop)
		var kitties: Dictionary[int, Array] = {}
		for play: KittyPlay in _plays(loop):
			if play.landlord == RunLoop.PLAYER:
				kitties[play.round_number] = play.kitty
		for play: KittyPlay in _plays(loop):
			var earlier: int = play.round_number - 1
			if play.seat != RunLoop.PLAYER or play.landlord != RunLoop.PLAYER:
				continue
			if not kitties.has(earlier):
				continue
			pairs += 1
			for card_id: int in play.doubled():
				assert_bool(play.kitty.has(card_id)).is_true()
			for card: CardInstance in play.cards:
				var only_last: bool = (
					kitties[earlier].has(card.id()) and not play.kitty.has(card.id())
				)
				if only_last:
					assert_bool(play.doubled().has(card.id())).is_false()
	assert_int(pairs).is_greater(0)


func test_a_save_mid_round_resumes_to_the_same_doublings() -> void:
	var checked: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		var script: RunScript = RunScript.new()
		var doubled_once: Callable = func() -> bool:
			for play: KittyPlay in _plays(loop):
				if not play.doubled().is_empty():
					return true
			return false
		for _step: int in STEPS:
			if doubled_once.call() and loop.awaiting() == RunLoop.Awaiting.PLAYER_PLAY:
				break
			if loop.awaiting() == RunLoop.Awaiting.PLAYER_BID:
				loop.player_bid(true)
			elif not script.act(loop):
				break
		if loop.awaiting() != RunLoop.Awaiting.PLAYER_PLAY:
			continue
		var saved: Dictionary = JSON.parse_string(JSON.stringify(loop.record.to_dict()))
		var none: Array[ModifierDef] = []
		var resumed: RunLoop = RunRecord.resume(
			saved, RunScript.bots(), DebuffScript.hard_sets(), RunDefaults.PARAMS, none
		)
		assert_object(resumed).is_not_null()
		assert_array(_doublings(resumed)).is_equal(_doublings(loop))
		_drive(loop)
		_drive(resumed)
		assert_array(_doublings(resumed)).is_equal(_doublings(loop))
		checked += 1
	assert_int(checked).is_greater(1)


## How many rounds have started in the log so far.
static func _started(loop: RunLoop) -> int:
	var count: int = 0
	for event: RunEvent in loop.events():
		if event.round_event != null and event.round_event.type == RoundEvent.Type.ROUND_STARTED:
			count += 1
	return count


## The rounds, counted from 0, that were dealt again before they started.
static func _redealt_rounds(loop: RunLoop) -> Array[int]:
	var found: Array[int] = []
	var rounds: int = -1
	var pending: bool = false
	for event: RunEvent in loop.events():
		if event.type == RunEvent.Type.REDEALT:
			pending = true
		elif event.round_event != null and event.round_event.type == RoundEvent.Type.ROUND_STARTED:
			rounds += 1
			if pending:
				found.append(rounds)
			pending = false
	return found


## Each play's doubled card IDs, in order.
func _doublings(loop: RunLoop) -> Array:
	var all: Array = []
	for play: KittyPlay in _plays(loop):
		all.append(play.doubled())
	return all


static func _ids(cards: Array[CardInstance]) -> Array[int]:
	var ids: Array[int] = []
	for card: CardInstance in cards:
		ids.append(card.id())
	return ids
