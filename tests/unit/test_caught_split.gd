extends GdUnitTestSuite
## A caught liar gets nothing from that split (ADR 0047): its need is 0 for the split, and
## the pool is shared among the other claimants by their needs. When every claim is
## caught nobody is paid, the brigade takes the pool, and the split says so and counts as
## a Commons shortfall. The player and villagers alike.

const POOL: int = 1000
## The player's claim when it lies: far above the true need.
const LIE: int = 90


## A split of POOL with the landlord in seat 1, the player in seat 0 claiming need, and the
## villager in seat 2 honest or lying. Every face of the die audits when audited.
func _split(need: int, villager_lies: bool, audited: bool) -> Dictionary:
	var state: RunState = RunState.new(7)
	state.landlord_seat = 1
	state.commons_pool = POOL
	var configs: Array[BotConfig] = RunScript.bots()
	configs[2].honesty = 0.0 if villager_lies else 1.0
	var events: Array[RunEvent] = []
	var caught: Array[int] = []
	var faces: int = RunPools.AUDIT.die_sides if audited else 0
	var short: bool = RoundBanking.split(
		state, 0, need, configs, RunDefaults.PARAMS, events, faces, caught
	)
	var paid: Dictionary[int, int] = {}
	var forfeits: Array[RunEvent] = []
	for event: RunEvent in events:
		if event.type == RunEvent.Type.SHARE_PAID:
			paid[event.seat] = event.value
		elif event.type == RunEvent.Type.COMMONS_FORFEITED:
			forfeits.append(event)
	return {
		"state": state,
		"caught": caught,
		"short": short,
		"paid": paid,
		"forfeits": forfeits,
	}


func test_a_caught_player_is_paid_nothing_and_the_villager_takes_the_pool() -> void:
	var result: Dictionary = _split(LIE, false, true)
	assert_array(result["caught"]).contains_exactly([0])
	assert_dict(result["paid"]).is_equal({0: 0, 2: POOL})
	var state: RunState = result["state"]
	assert_float(state.set_progress).is_equal(0.0)
	assert_int(state.commons_received).is_equal(0)
	assert_int(state.commons_paid).is_equal(POOL)
	assert_bool(result["short"]).is_false()
	assert_array(result["forfeits"]).is_empty()


func test_a_caught_villager_is_paid_nothing_and_the_player_takes_the_pool() -> void:
	var result: Dictionary = _split(RunDefaults.PARAMS.base_need, true, true)
	assert_array(result["caught"]).contains_exactly([2])
	assert_dict(result["paid"]).is_equal({0: POOL, 2: 0})
	var state: RunState = result["state"]
	assert_float(state.set_progress).is_equal(float(POOL))
	assert_bool(result["short"]).is_false()


func test_when_every_claim_is_caught_nobody_is_paid_and_the_pool_is_lost() -> void:
	var result: Dictionary = _split(LIE, true, true)
	assert_array(result["caught"]).contains_exactly_in_any_order([0, 2])
	assert_dict(result["paid"]).is_equal({0: 0, 2: 0})
	var forfeits: Array[RunEvent] = []
	forfeits.assign(result["forfeits"])
	assert_int(forfeits.size()).is_equal(1)
	assert_int(forfeits[0].value).is_equal(POOL)
	var state: RunState = result["state"]
	assert_int(state.commons_pool).is_equal(0)
	assert_int(state.commons_paid).is_equal(0)
	assert_float(state.set_progress).is_equal(0.0)
	# Nobody was fed from the Commons: a shortfall.
	assert_bool(result["short"]).is_true()


func test_with_nobody_caught_the_pool_is_split_by_the_needs_claimed() -> void:
	var result: Dictionary = _split(LIE, true, false)
	assert_array(result["caught"]).is_empty()
	var paid: Dictionary[int, int] = result["paid"]
	var villager: int = RunDefaults.PARAMS.base_need
	villager += maxi(roundi(villager * RunScript.bots()[2].lie_share), BotConfig.TABLE.lie_floor)
	var expected: PackedInt64Array = Banking.split(POOL, PackedInt64Array([LIE, villager]))
	assert_dict(paid).is_equal({0: expected[0], 2: expected[1]})
	assert_int(paid[0] + paid[2]).is_equal(POOL)


## Whatever is caught, what is paid adds up to the pool, or to nothing when no claim stood.
func test_the_shares_paid_sum_to_the_pool_or_to_nothing() -> void:
	for need: int in [RunDefaults.PARAMS.base_need, LIE]:
		for lies: bool in [false, true]:
			for audited: bool in [false, true]:
				var result: Dictionary = _split(need, lies, audited)
				var paid: Dictionary[int, int] = result["paid"]
				var caught: Array = result["caught"]
				var everyone: bool = caught.size() == 2
				assert_int(paid[0] + paid[2]).is_equal(0 if everyone else POOL)
