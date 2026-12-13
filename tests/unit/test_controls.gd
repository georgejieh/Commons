extends GdUnitTestSuite
## Which cards count as controls, judged from the cards a seat has not seen.

var _table: BotTable = BotTable.new(RuleSet.default_rules(), Ranks.identity_map())


func _view(seats: Array[String], plays: Array[String] = [], seat: int = 0) -> SeatView:
	var map: PackedByteArray = _table.rank_map
	var round_state: RoundState = RoundState.new(
		RoundScript.stacked_deal(seats, ""), 0, SeatRules.uniform(_table.rules, map)
	)
	for text: String in plays:
		if text.is_empty():
			round_state.apply(RoundAction.new(round_state.seat_to_act()))
		else:
			round_state.apply(RoundScript.play(round_state, text))
	return round_state.view_for(seat)


func _pattern(text: String) -> Pattern:
	return Classifier.classify(RankText.counts(text), _table.rules, _table.rank_map).pattern


func _controls(view: SeatView, group: String, largest: int = 17) -> Controls:
	var groups: Array[Pattern] = [_pattern(group)]
	return Controls.new(groups, UnseenCards.from_view(view), largest, _table)


func test_unseen_is_the_deck_less_own_cards_and_plays() -> void:
	var view: SeatView = _view(["334", "5", "6"], ["3"])
	var unseen: PackedByteArray = UnseenCards.from_view(view)
	assert_int(unseen[Ranks.THREE]).is_equal(2)
	assert_int(unseen[Ranks.FOUR]).is_equal(3)
	assert_int(unseen[Ranks.FIVE]).is_equal(4)
	assert_int(unseen[Ranks.BIG_JOKER]).is_equal(1)


func test_a_lone_two_with_both_jokers_unseen_is_no_control() -> void:
	var controls: Controls = _controls(_view(["2345", "6", "7"]), "2")
	assert_bool(controls.flags[0]).is_false()
	assert_int(controls.effective_hands).is_equal(1)


func test_a_big_joker_single_is_a_control() -> void:
	var controls: Controls = _controls(_view(["b345", "6", "7"]), "b")
	assert_bool(controls.flags[0]).is_true()
	assert_int(controls.effective_hands).is_equal(0)


func test_the_top_straight_is_a_control() -> void:
	var view: SeatView = _view(["TJQKA3", "4", "5"])
	assert_bool(_controls(view, "TJQKA").flags[0]).is_true()
	assert_bool(_controls(view, "789TJ").flags[0]).is_false()


func test_the_last_bomb_rank_seen_makes_a_bomb_a_control() -> void:
	var view: SeatView = _view(["AAAA2222sb3", "4", "5"])
	assert_bool(_controls(view, "2222").flags[0]).is_true()
	assert_bool(_controls(view, "AAAA").flags[0]).is_true()
	var low_view: SeatView = _view(["4444", "5", "6"])
	assert_bool(_controls(low_view, "4444").flags[0]).is_false()


func test_an_answer_larger_than_any_hand_does_not_count() -> void:
	var view: SeatView = _view(["34567", "8", "9"])
	assert_bool(_controls(view, "34567", 17).flags[0]).is_false()
	assert_bool(_controls(view, "34567", 4).flags[0]).is_true()


## Builds a position where seat 1 holds KKKK and one card of every higher rank, and the
## player (seat 0) holds QQQQ and, when `cadre` is given, that Cadre.
func _bomb_position(cadre: String) -> BotPosition:
	var stack: ModifierStack = ModifierStack.new()
	if not cadre.is_empty():
		stack.add(ResourceLoader.load("res://data/modifiers/%s.tres" % cadre), 0)
	var rules: SeatRules = SeatRules.new(stack)
	var deal: DealResult = RoundScript.stacked_deal(["QQQQ3", "KKKKA2b", "45"], "")
	var round_state: RoundState = RoundState.new(deal, 1, rules)
	rules.refresh()
	var view: SeatView = round_state.view_for(1)
	var config: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD)
	var table: BotTable = BotTable.of_seat(rules, 1)
	var scorer: CandidateScorer = CandidateScorer.new(view.own_counts, table, config.weights)
	return BotPosition.new(view, table, config, scorer)


func _bomb_flag(position: BotPosition) -> bool:
	for index: int in position.groups.size():
		var group: Pattern = position.groups[index]
		if group.type == Pattern.Type.BOMB and group.main_rank == Ranks.KING:
			return position.controls.flags[index]
	fail("no bomb of Ks in the hand's groups")
	return false


## A bot's bomb is judged under the rank order that applies after a bomb. With no Cadre
## nothing unseen beats KKKK. With the player holding Cultural Revolution, which reverses
## the order after a bomb, the player's unseen QQQQ beats it, so it is not a control.
func test_a_bomb_is_judged_under_the_order_a_bomb_brings() -> void:
	assert_bool(_bomb_flag(_bomb_position(""))).is_true()
	assert_bool(_bomb_flag(_bomb_position("cultural_revolution"))).is_false()
