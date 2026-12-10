extends GdUnitTestSuite
## A round has stakes (ADR 0047): once its multipliers are in, the losing side gives the
## winners loser_pays_percent of what it scored. A landlord's win takes rent from each
## peasant; a peasants' win seizes the landlord's share and halves it between them. Each
## share is rounded down to a whole point, a total below zero gives nothing, and the three
## totals keep their sum.


func _params(percent: int) -> ScoreParams:
	var params: ScoreParams = Scorer.DEFAULT_PARAMS.duplicate()
	params.loser_pays_percent = percent
	return params


## A loser's share at the starting percent, as the rule rounds it.
func _share(total: float) -> float:
	return floorf(total * 33 / 100.0)


func _sum(totals: PackedFloat64Array) -> float:
	var sum: float = 0.0
	for total: float in totals:
		sum += total
	return sum


func test_the_share_starts_at_a_third() -> void:
	assert_int(Scorer.DEFAULT_PARAMS.loser_pays_percent).is_equal(33)


func test_a_landlord_win_takes_rent_from_each_peasant_whoever_is_landlord() -> void:
	for landlord: int in Seats.COUNT:
		var totals: PackedFloat64Array = PackedFloat64Array([30.0, 60.0, 91.5])
		totals[landlord] = 100.0
		var peasants: Array[float] = []
		for seat: int in Seats.COUNT:
			if seat != landlord:
				peasants.append(totals[seat])
		var moved: float = RoundTotals.stakes(totals, landlord, landlord, _params(33))
		var expected: float = _share(peasants[0]) + _share(peasants[1])
		assert_float(moved).is_equal(expected)
		assert_float(totals[landlord]).is_equal(100.0 + expected)
		var index: int = 0
		for seat: int in Seats.COUNT:
			if seat != landlord:
				assert_float(totals[seat]).is_equal(peasants[index] - _share(peasants[index]))
				index += 1
		assert_float(_sum(totals)).is_equal(100.0 + peasants[0] + peasants[1])


func test_a_peasant_win_seizes_the_landlords_share_and_halves_it() -> void:
	for landlord: int in Seats.COUNT:
		var totals: PackedFloat64Array = PackedFloat64Array([20.0, 20.0, 20.0])
		totals[landlord] = 100.0
		var winner: int = (landlord + 1) % Seats.COUNT
		var moved: float = RoundTotals.stakes(totals, landlord, winner, _params(33))
		assert_float(moved).is_equal(33.0)
		assert_float(totals[landlord]).is_equal(67.0)
		# 33 is odd: the lower peasant seat takes the extra point, so all of it is paid.
		var first: int = 0 if landlord != 0 else 1
		var second: int = 3 - landlord - first
		assert_float(totals[first]).is_equal(37.0)
		assert_float(totals[second]).is_equal(36.0)
		assert_float(_sum(totals)).is_equal(140.0)


func test_a_spring_and_an_anti_spring_pay_on_the_multiplied_totals() -> void:
	var rules: RuleSet = RuleSet.default_rules()
	var scores: PackedFloat64Array = PackedFloat64Array([50.0, 40.0, 30.0])
	var spring: PackedFloat64Array = RoundTotals.totals(
		scores, 0, 0, RoundEvent.Finish.SPRING, rules
	)
	var start: float = _sum(spring)
	var peasant_pay: float = _share(spring[1]) + _share(spring[2])
	assert_float(RoundTotals.stakes(spring, 0, 0, _params(33))).is_equal(peasant_pay)
	assert_float(_sum(spring)).is_equal(start)
	var anti: PackedFloat64Array = RoundTotals.totals(
		scores, 0, 1, RoundEvent.Finish.ANTI_SPRING, rules
	)
	start = _sum(anti)
	var landlord_pay: float = _share(anti[0])
	assert_float(RoundTotals.stakes(anti, 0, 1, _params(33))).is_equal(landlord_pay)
	assert_float(_sum(anti)).is_equal(start)


func test_a_zero_or_negative_total_gives_nothing() -> void:
	var totals: PackedFloat64Array = PackedFloat64Array([-50.0, 0.0, 90.0])
	assert_float(RoundTotals.stakes(totals, 2, 2, _params(33))).is_equal(0.0)
	assert_array(Array(totals)).is_equal([-50.0, 0.0, 90.0])
	var seized: PackedFloat64Array = PackedFloat64Array([-12.0, 40.0, 40.0])
	assert_float(RoundTotals.stakes(seized, 0, 1, _params(33))).is_equal(0.0)
	assert_array(Array(seized)).is_equal([-12.0, 40.0, 40.0])


func test_the_percent_is_read_from_the_data() -> void:
	var half: PackedFloat64Array = PackedFloat64Array([100.0, 41.0, 60.0])
	assert_float(RoundTotals.stakes(half, 0, 0, _params(50))).is_equal(20.0 + 30.0)
	assert_array(Array(half)).is_equal([150.0, 21.0, 30.0])
	var none: PackedFloat64Array = PackedFloat64Array([100.0, 41.0, 60.0])
	assert_float(RoundTotals.stakes(none, 0, 0, _params(0))).is_equal(0.0)
	assert_array(Array(none)).is_equal([100.0, 41.0, 60.0])


func test_a_round_with_no_winner_moves_nothing() -> void:
	var totals: PackedFloat64Array = PackedFloat64Array([100.0, 41.0, 60.0])
	assert_float(RoundTotals.stakes(totals, 0, Seats.NONE, _params(33))).is_equal(0.0)
	assert_array(Array(totals)).is_equal([100.0, 41.0, 60.0])


func test_fractions_stay_with_their_seat_and_the_sum_holds() -> void:
	var totals: PackedFloat64Array = PackedFloat64Array([12.75, 99.5, 3.25])
	var start: float = _sum(totals)
	var moved: float = RoundTotals.stakes(totals, 0, 0, _params(33))
	assert_float(moved).is_equal(_share(99.5) + _share(3.25))
	assert_float(_sum(totals)).is_equal_approx(start, 1e-9)
