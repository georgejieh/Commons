class_name TournamentRun
extends RefCounted
## Plays a tournament between two named bot configurations, every seat deciding as the game's
## villagers do, through PlayRanker. Optional wild ranks (drawn per deal from a seeded stream,
## so both games of a deal share them) and bigger bombs apply to every seat.

const DUPLICATE: String = "duplicate"
const BIDDING: String = "bidding"
const CONFIGS: Dictionary[String, BotConfig.Tier] = {
	"easy": BotConfig.Tier.EASY,
	"medium": BotConfig.Tier.MEDIUM,
	"hard": BotConfig.Tier.HARD,
	"expert": BotConfig.Tier.EXPERT,
}
const MAX_WILD: int = 2
const WILD_STREAM: String = "wild"

var tally: TournamentTally = TournamentTally.new()
## Number of wild ranks in each game (0 to 2), and whether five or more cards of a rank are a bomb.
var wild: int = 0
var big_bombs: bool = false
## One JSON line per game, kept only when asked for.
var log_lines: PackedStringArray = PackedStringArray()

var _first: String
var _second: String
var _first_seed: int
var _keep_log: bool
var _table: SeatRules = SeatRules.uniform(RuleSet.default_rules(), Ranks.identity_map())
var _ranker: PlayRanker = PlayRanker.new()
var _configs: Dictionary[String, BotConfig] = {}


func _init(first: String, second: String, first_seed: int = 0, keep_log: bool = false) -> void:
	_first = first
	_second = second
	_first_seed = first_seed
	_keep_log = keep_log
	for name: String in [first, second]:
		_configs[name] = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, CONFIGS[name])


## Plays each deal twice with the sides swapped, so `games` rounds down to an even number.
func play_duplicate(games: int) -> void:
	@warning_ignore("integer_division")
	for deal: int in games / 2:
		var deal_seed: int = _first_seed + deal
		_play(DUPLICATE, deal_seed, 0, [_first, _second, _second])
		_play(DUPLICATE, deal_seed, 0, [_second, _first, _first])


## Plays `games` games where bidding picks the landlord, with the first config in each seat in
## turn. A deal nobody claims is skipped, so fewer games may be played.
func play_bidding(games: int) -> void:
	for game: int in games:
		var game_seed: int = _first_seed + game
		var names: Array[String] = [_second, _second, _second]
		names[game % Seats.COUNT] = _first
		@warning_ignore("integer_division")
		var first_bidder: int = (game + game / Seats.COUNT) % Seats.COUNT
		var table: BotTable = BotTable.new(rules_for(game_seed), Ranks.identity_map())
		var bidding: Bidding = SelfPlay.bid_round(
			SelfPlay.deal_from_seed(game_seed), _seat_configs(names), table, first_bidder
		)
		if not bidding.needs_redeal():
			_play(BIDDING, game_seed, bidding.landlord(), names)


func _play(mode: String, game_seed: int, landlord: int, names: Array[String]) -> void:
	var deal: DealResult = SelfPlay.deal_from_seed(game_seed)
	var seats: Array[BotConfig] = _seat_configs(names)
	var table: SeatRules = _table
	if wild > 0 or big_bombs:
		table = SeatRules.uniform(rules_for(game_seed), Ranks.identity_map())
	var result: SelfPlayResult = SelfPlay.play_round(
		deal, landlord, seats, table, Time.get_ticks_usec, _ranker.decide
	)
	tally.add(mode, names, result)
	if _keep_log:
		log_lines.append(TournamentLog.line(game_seed, deal, names, result))


## Returns the rules for the games of the deal with `game_seed`.
func rules_for(game_seed: int) -> RuleSet:
	if wild == 0 and not big_bombs:
		return RuleSet.default_rules()
	var params: RuleParams = RuleSet.DEFAULT_PARAMS.copy()
	params.five_plus_is_bomb = params.five_plus_is_bomb or big_bombs
	params.wild_ranks = wild_ranks_for(game_seed, wild)
	return RuleSet.new(params)


## Returns `count` different ranks from 3 to 2, drawn from the deal's wild stream.
static func wild_ranks_for(game_seed: int, count: int) -> Array[int]:
	var stream: RandomStream = RandomStream.new(RandomStreams.derive_seed(game_seed, WILD_STREAM))
	var ranks: Array[int] = []
	while ranks.size() < mini(count, MAX_WILD):
		var rank: int = stream.next_int(Ranks.THREE, Ranks.TWO)
		if not ranks.has(rank):
			ranks.append(rank)
	return ranks


func _seat_configs(names: Array[String]) -> Array[BotConfig]:
	var seats: Array[BotConfig] = []
	for name: String in names:
		seats.append(_configs[name])
	return seats
