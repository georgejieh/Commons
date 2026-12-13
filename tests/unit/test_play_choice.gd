extends GdUnitTestSuite
## How a villager chooses from a ranking whose results are made up here: a liked play within
## its liking, the cap on plays stronger than the policy's below Expert, Expert's margin, a
## peasant's room and spite, and the decisions that need no ranking at all. Also how plays are
## grouped, when a liking counts and how the config turns its traits into a room weight.

## A landlord's lead with singles, pairs, a trio and a straight to choose from.
const LEAD: Array[String] = ["3399TJQKA8", "4578", "6KA"]
## A peasant following a single, with singles and a pass to choose from.
const FOLLOW: Array[String] = ["39TJQ", "4578", "6KA"]
## A landlord leading a single, then a peasant holding exactly the two jokers.
const JOKERS: Array[String] = ["34567899TJQK", "sb", "4TJQKA"]
## A peasant holding a bomb, with the partner's single or the landlord's on the table.
const BOMB_SEATS: Array[String] = ["3999TJQK", "5555789", "4TJQKA2"]
const DEALS: int = 100

var _table: BotTable = BotTable.new(RuleSet.default_rules(), Ranks.identity_map())


func _ranking(seats: Array[String], plays: Array[String], config: BotConfig) -> PlayRanking:
	var round_state: RoundState = BotScript.round_after(seats, plays)
	var seat: int = round_state.seat_to_act()
	return PlayRanking.new(round_state.view_for(seat), round_state.legal_moves(), _table, config)


# Every play rolled out on DEALS deals, `won` deals won by each, and `room` deals with room.
func _read(ranking: PlayRanking, won: Array[int], room: Array[int]) -> void:
	var results: PackedInt32Array = PackedInt32Array()
	var rooms: PackedInt32Array = PackedInt32Array()
	for index: int in ranking.plays.size():
		results.append_array([DEALS, won[index]])
		rooms.append_array([room[index], 0, 0])
	assert_bool(ranking.read(results, rooms)).is_true()


# `count` copies of `value`.
func _each(count: int, value: int) -> Array[int]:
	var found: Array[int] = []
	found.resize(count)
	found.fill(value)
	return found


# The first ranked play, after the policy's, of a type other than the policy's.
func _other(ranking: PlayRanking) -> int:
	for index: int in range(1, ranking.plays.size()):
		if ranking.plays[index].type != ranking.policy.pattern.type:
			return index
	return -1


# A Hard config that likes the type of the first ranked play unlike the policy's, by `size`,
# and that play's index.
func _liking(size: float) -> Array:
	var plain: PlayRanking = _ranking(LEAD, [], BotConfig.new())
	var other: int = _other(plain)
	var config: BotConfig = BotConfig.new()
	config.liking.resize(Pattern.Type.size())
	config.liking[plain.plays[other].type] = size
	return [config, other]


func test_a_liked_play_is_taken_within_its_liking_and_not_beyond() -> void:
	var liked: Array = _liking(0.1)
	var config: BotConfig = liked[0]
	var other: int = liked[1]
	var ranking: PlayRanking = _ranking(LEAD, [], config)
	assert_object(ranking.decided).is_null()
	var won: Array[int] = _each(ranking.plays.size(), 20)
	won[PlayRanking.POLICY] = 60
	won[other] = 55
	_read(ranking, won, _each(won.size(), 0))
	assert_bool(PlayChoice.choose(ranking).pattern.equals(ranking.plays[other])).is_true()
	won[other] = 45
	_read(ranking, won, _each(won.size(), 0))
	assert_object(PlayChoice.choose(ranking)).is_same(ranking.policy)


func test_a_stronger_play_counts_as_the_policys_below_expert() -> void:
	var liked: Array = _liking(0.1)
	var ranking: PlayRanking = _ranking(LEAD, [], liked[0])
	var won: Array[int] = _each(ranking.plays.size(), 20)
	won[PlayRanking.POLICY] = 60
	var config: BotConfig = liked[0]
	var stronger: int = 1
	while config.liking_for(ranking.plays[stronger].type) > 0.0:
		stronger += 1
	won[stronger] = 95
	_read(ranking, won, _each(won.size(), 0))
	assert_float(ranking.estimates()[stronger]).is_equal_approx(0.6, 1e-9)
	assert_object(PlayChoice.choose(ranking)).is_same(ranking.policy)


func test_expert_takes_a_stronger_play_only_past_the_margin() -> void:
	var expert: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT)
	var ranking: PlayRanking = _ranking(LEAD, [], expert)
	assert_object(ranking.decided).is_null()
	var needed: int = ceili(DEALS * expert.weights.expert_margin)
	var won: Array[int] = _each(ranking.plays.size(), 20)
	won[PlayRanking.POLICY] = 60
	won[1] = 60 + needed - 1
	_read(ranking, won, _each(won.size(), 0))
	assert_object(PlayChoice.choose(ranking)).is_same(ranking.policy)
	won[1] = 60 + needed
	_read(ranking, won, _each(won.size(), 0))
	var play: BotPlay = PlayChoice.choose(ranking)
	assert_bool(play.pattern.equals(ranking.plays[1])).is_true()
	assert_int(play.rationale).is_equal(BotRationale.Code.SEARCHED)


func test_the_margin_rounds_up_and_needs_a_lead() -> void:
	assert_bool(PlayRanking.clears_margin(12, 100, 0.125)).is_false()
	assert_bool(PlayRanking.clears_margin(13, 100, 0.125)).is_true()
	assert_bool(PlayRanking.clears_margin(1, 12, 0.125)).is_false()
	assert_bool(PlayRanking.clears_margin(2, 12, 0.125)).is_true()
	assert_bool(PlayRanking.clears_margin(0, 48, 0.0)).is_false()


func test_a_helpful_peasant_takes_a_play_that_leaves_room() -> void:
	var config: BotConfig = BotConfig.new()
	config.room = BotConfig.TABLE.room[Personality.Level.HIGH]
	var ranking: PlayRanking = _ranking(FOLLOW, ["3"], config)
	assert_object(ranking.decided).is_null()
	var other: int = 1
	var won: Array[int] = _each(ranking.plays.size(), 20)
	won[PlayRanking.POLICY] = 60
	won[other] = 58
	var room: Array[int] = _each(won.size(), 0)
	room[other] = DEALS
	_read(ranking, won, room)
	assert_bool(PlayChoice.choose(ranking).pattern.equals(ranking.plays[other])).is_true()


func test_a_spiteful_peasant_takes_a_play_that_leaves_no_room() -> void:
	var config: BotConfig = BotConfig.new()
	config.grudge = 1000.0
	config.memory = PackedFloat32Array([1.0, 1.0, 1.0])
	var ranking: PlayRanking = _ranking(FOLLOW, ["3"], config)
	assert_float(PlayChoice.room_weight(ranking.position)).is_less(0.0)
	var other: int = 1
	var won: Array[int] = _each(ranking.plays.size(), 20)
	won[PlayRanking.POLICY] = 60
	won[other] = 50
	var room: Array[int] = _each(won.size(), 0)
	room[PlayRanking.POLICY] = DEALS
	_read(ranking, won, room)
	assert_bool(PlayChoice.choose(ranking).pattern.equals(ranking.plays[other])).is_true()


func test_the_landlord_weighs_no_room() -> void:
	var config: BotConfig = BotConfig.new()
	config.room = BotConfig.TABLE.room[Personality.Level.HIGH]
	config.grudge = 1000.0
	config.memory = PackedFloat32Array([1.0, 1.0, 1.0])
	var ranking: PlayRanking = _ranking(LEAD, [], config)
	assert_float(PlayChoice.room_weight(ranking.position)).is_equal(0.0)
	assert_object(ranking.decided).is_same(ranking.policy)


func test_nothing_to_choose_by_needs_no_ranking() -> void:
	var hard: PlayRanking = _ranking(LEAD, [], BotConfig.new())
	assert_object(hard.decided).is_same(hard.policy)
	var peasant: PlayRanking = _ranking(FOLLOW, ["3"], BotConfig.new())
	assert_object(peasant.decided).is_same(peasant.policy)
	var round_state: RoundState = BotScript.round_after(LEAD)
	var view: SeatView = round_state.view_for(0)
	var legal: Array[Pattern] = round_state.legal_moves()
	var missing: PlayRanker = PlayRanker.new(&"NoSuchLibrary")
	var play: BotPlay = missing.decide(view, legal, _table, BotConfig.new())
	assert_object(play).is_not_null()
	assert_int(play.rationale).is_not_equal(BotRationale.Code.SEARCHED)


func test_a_play_that_empties_the_hand_is_always_taken() -> void:
	var expert: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT)
	var ranking: PlayRanking = _ranking(["3334", "4578", "6KA"], [], expert)
	assert_object(ranking.decided).is_not_null()
	assert_int(ranking.decided.rationale).is_equal(BotRationale.Code.GO_OUT)
	assert_int(ranking.decided.pattern.card_count).is_equal(4)


func _liking_of(type: Pattern.Type, size: float) -> BotConfig:
	var config: BotConfig = BotConfig.new()
	config.liking.resize(Pattern.Type.size())
	config.liking[type] = size
	return config


func _position(round_state: RoundState, config: BotConfig) -> BotPosition:
	var view: SeatView = round_state.view_for(round_state.seat_to_act())
	var scorer: CandidateScorer = CandidateScorer.new(view.own_counts, _table, config.weights)
	return BotPosition.new(view, _table, config, scorer)


func _classified(text: String, rules: RuleSet) -> Pattern:
	return Classifier.classify(RankText.counts(text), rules, Ranks.identity_map()).pattern


func test_a_play_that_empties_the_hand_is_taken_without_a_ranking_below_expert() -> void:
	var easy: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EASY)
	var ranking: PlayRanking = _ranking(JOKERS, ["3"], easy)
	assert_int(ranking.policy.pattern.card_count).is_equal(1)
	assert_object(ranking.decided).is_not_null()
	assert_int(ranking.decided.pattern.type).is_equal(Pattern.Type.ROCKET)
	assert_int(ranking.decided.rationale).is_equal(BotRationale.Code.GO_OUT)


func test_a_play_that_empties_the_hand_beats_a_liking_below_expert() -> void:
	var easy: BotConfig = _liking_of(Pattern.Type.SINGLE, 0.2)
	easy.tier = BotConfig.Tier.EASY
	var ranking: PlayRanking = _ranking(JOKERS, ["3"], easy)
	assert_int(ranking.policy.pattern.type).is_equal(Pattern.Type.SINGLE)
	assert_object(ranking.decided).is_not_null()
	assert_int(ranking.decided.pattern.type).is_equal(Pattern.Type.ROCKET)


func test_bombs_of_one_rank_and_different_sizes_are_ranked_apart() -> void:
	var params: RuleParams = RuleSet.DEFAULT_PARAMS.copy()
	params.five_plus_is_bomb = true
	var rules: RuleSet = RuleSet.new(params)
	var counts: PackedByteArray = RankText.counts("55555333")
	var scorer: CandidateScorer = CandidateScorer.new(counts, _table, BotConfig.DEFAULT_WEIGHTS)
	var four: Pattern = _classified("5555", rules)
	var five: Pattern = _classified("55555", rules)
	assert_int(four.card_count).is_equal(4)
	assert_int(five.card_count).is_equal(5)
	assert_int(PlayRanking.grouped([four, five], four, scorer).size()).is_equal(2)


func test_plays_of_a_rank_that_differ_only_in_kickers_are_ranked_once() -> void:
	var rules: RuleSet = RuleSet.default_rules()
	var counts: PackedByteArray = RankText.counts("55534")
	var scorer: CandidateScorer = CandidateScorer.new(counts, _table, BotConfig.DEFAULT_WEIGHTS)
	var with_three: Pattern = _classified("5553", rules)
	var with_four: Pattern = _classified("5554", rules)
	assert_bool(with_three.equals(with_four)).is_false()
	assert_int(PlayRanking.grouped([with_three, with_four], with_three, scorer).size()).is_equal(1)


func test_a_liking_for_bombs_does_not_count_on_the_partners_play() -> void:
	var config: BotConfig = _liking_of(Pattern.Type.BOMB, 0.2)
	config.liking[Pattern.Type.ROCKET] = 0.2
	var bomb: Pattern = _classified("5555", RuleSet.default_rules())
	var rocket: Pattern = _classified("sb", RuleSet.default_rules())
	var partner: BotPosition = _position(
		BotScript.round_after(BOMB_SEATS, ["3", "", "4", ""]), config
	)
	assert_int(partner.trick_owner()).is_equal(partner.teammate)
	assert_float(PlayChoice.liking(partner, bomb)).is_equal(0.0)
	assert_float(PlayChoice.liking(partner, rocket)).is_equal(0.0)
	var landlords: BotPosition = _position(BotScript.round_after(BOMB_SEATS, ["3"]), config)
	assert_int(landlords.trick_owner()).is_equal(0)
	assert_float(PlayChoice.liking(landlords, bomb)).is_equal_approx(0.2, 1e-6)
	assert_float(PlayChoice.liking(landlords, rocket)).is_equal_approx(0.2, 1e-6)
	var own: BotPosition = _position(BotScript.round_after(BOMB_SEATS, ["3", "4", "5"]), config)
	assert_int(own.teammate).is_equal(Seats.NONE)
	assert_float(PlayChoice.liking(own, bomb)).is_equal_approx(0.2, 1e-6)


func test_a_ranking_cannot_differ_when_it_likes_only_bombs_on_the_partners_play() -> void:
	var config: BotConfig = _liking_of(Pattern.Type.BOMB, 0.2)
	var partner: PlayRanking = _ranking(BOMB_SEATS, ["3", "", "4", ""], config)
	var bombs: int = 0
	for play: Pattern in partner.plays:
		bombs += 1 if play.is_bomb() else 0
	assert_int(bombs).is_greater(0)
	assert_int(partner.plays.size()).is_greater(1)
	assert_float(PlayChoice.room_weight(partner.position)).is_equal(0.0)
	assert_bool(PlayChoice.can_differ(partner)).is_false()
	assert_object(partner.decided).is_same(partner.policy)
	var landlords: PlayRanking = _ranking(BOMB_SEATS, ["3"], config)
	assert_bool(PlayChoice.can_differ(landlords)).is_true()
	assert_object(landlords.decided).is_null()


func test_team_room_is_the_room_and_loyalty_capped_at_the_highest_room() -> void:
	var table: PersonalityTable = BotConfig.TABLE
	var config: BotConfig = BotConfig.new()
	config.room = table.room[Personality.Level.MID]
	assert_float(config.team_room()).is_equal_approx(config.room, 1e-9)
	config.loyalty = 0.1
	var raised: float = config.room + 0.1 * table.loyalty_room
	assert_float(raised).is_less(table.room[Personality.Level.HIGH])
	assert_float(config.team_room()).is_equal_approx(raised, 1e-9)
	config.loyalty = 10.0
	assert_float(config.team_room()).is_equal_approx(table.room[Personality.Level.HIGH], 1e-9)


func test_room_weight_turns_toward_spite_as_the_grudge_grows() -> void:
	var table: PersonalityTable = BotConfig.TABLE
	var config: BotConfig = BotConfig.new()
	config.room = table.room[Personality.Level.MID]
	config.memory = PackedFloat32Array([0.0, 1.0, 0.0])
	assert_float(config.room_weight(1)).is_equal_approx(config.team_room(), 1e-9)
	config.grudge = 2.0
	assert_float(config.room_weight(2)).is_equal_approx(config.team_room(), 1e-9)
	# A grudge of 2 and a memory of 0.5 give a spite of 1, which turns half way.
	config.memory = PackedFloat32Array([0.0, 0.0, 0.5])
	var expected: float = config.team_room() * 0.5 - table.spite_room * 0.5
	assert_float(config.room_weight(2)).is_equal_approx(expected, 1e-9)
