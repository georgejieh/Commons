extends SceneTree
## Measures how villagers who choose from a ranking of every play differ: for each prototype
## villager, plays seeded duplicate deals between side A, that villager deciding by the
## native search's ranking and its own traits, and side B, Medium, Hard or a stock Expert
## searched natively. Writes one CSV row per villager and prints the distance between every
## two villagers' hand-type shares.
## The ranking deals the unseen cards uniformly, or by how well they explain the plays so far
## under --oversample, --doubt, --partial, --pool and --cutoff; each ranked decision's deals
## are compared with the true hands, and the distances by stage of the game go to a second
## CSV beside --out. With --partner NAME, A's two peasants are the villager under test and
## NAME, the villager taking the first peasant seat on even deals and the second on odd.
## --band, --liking and --cooperation replace those traits of the villagers under test.
## --their-liking GROUPS:SIZE gives every side B seat a type bias of SIZE for the hand types
## of the named groups (trios, pairs, chains, bombs, joined by "+"); --model rollouts gives
## B's seats that bias in A's rollouts, --model both in the replay that weighs dealt worlds
## too, and --model-size gives the model a size of its own.
## Exits 1 on an illegal action, a ranking the native search refuses, a first round that
## differs from GDScript under --check, or when the extension does not load.

const USAGE: String = (
	"search_styles.gd -- [--deals N] [--seed S] [--villager NAME|all] [--partner NAME]"
	+ " [--band F] [--liking F] [--cooperation F] [--budget N] [--first N] [--keep N]"
	+ " [--margin F] [--oversample N] [--doubt F] [--partial F] [--pool N] [--cutoff F]"
	+ " [--against medium|hard|expert] [--their-liking GROUPS:SIZE] [--model none|rollouts|both]"
	+ " [--model-size F] [--wild N] [--check N] [--extension PATH] [--out PATH]"
)
const DEFAULT_EXTENSION: String = "native/search_gd/search_gd.gdextension"
const DEFAULT_OUT: String = "reports/search_styles.csv"
## Added to the report's name for the hand distances by stage of the game.
const HANDS_SUFFIX: String = "_hands"
const ALL: String = "all"
## Worth a liked hand type adds to a play's win estimate.
const LIKING: float = 0.3
## Worth a helpful villager adds per unit of a play's room; a spiteful one subtracts it.
const COOPERATION: float = 0.2
const TRIOS: Array[Pattern.Type] = [
	Pattern.Type.TRIO, Pattern.Type.TRIO_SINGLE, Pattern.Type.TRIO_PAIR
]
const PAIRS: Array[Pattern.Type] = [Pattern.Type.PAIR]
const CHAINS: Array[Pattern.Type] = [
	Pattern.Type.STRAIGHT,
	Pattern.Type.PAIR_CHAIN,
	Pattern.Type.AIRPLANE,
	Pattern.Type.AIRPLANE_SINGLES,
	Pattern.Type.AIRPLANE_PAIRS,
]
const BOMBS: Array[Pattern.Type] = [Pattern.Type.BOMB, Pattern.Type.ROCKET]
const MSEC_PER_SEC: float = 1000.0

var _native: Object
var _halving: Vector3i
var _margin: float
var _inference: PackedFloat64Array
var _against: String
var _wild: int
var _check: int
var _partner: SearchStyle = null
var _habits: SearchHabits


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	var deals: int = options.integer("deals", 20, 1)
	var first_seed: int = options.integer("seed", 0, 0)
	_halving = Vector3i(
		options.integer("budget", 1000, 1),
		options.integer("first", 4, 1),
		options.integer("keep", 2, 1)
	)
	_margin = options.number("margin", BotConfig.DEFAULT_WEIGHTS.expert_margin, 0.0, 1.0)
	_inference = _inference_of(options)
	_against = options.text("against", "hard")
	if not SearchStrengthMatch.OPPONENTS.has(_against):
		options.refuse("--against takes medium, hard or expert, not '%s'." % _against)
	var groups: Dictionary[String, Array] = {
		"trios": TRIOS, "pairs": PAIRS, "chains": CHAINS, "bombs": BOMBS
	}
	_habits = SearchHabits.from_options(options, groups)
	_check = options.integer("check", 0, 0)
	_wild = options.integer("wild", 0, 0, TournamentRun.MAX_WILD)
	var extension: String = options.path("extension", DEFAULT_EXTENSION)
	var out: String = options.path("out", DEFAULT_OUT)
	var chosen: Array[SearchStyle] = _retuned(
		options, _chosen(options, options.text("villager", ALL))
	)
	if options.has("partner"):
		var named: Array[SearchStyle] = _chosen(options, options.text("partner"))
		_partner = named[0] if named.size() == 1 else null
	if options.failed():
		quit(2)
		return
	_native = SearchStrengthMatch.load_native(extension)
	if _native == null:
		quit(1)
		return
	quit(_run(chosen, deals, first_seed, out))


## Returns the prototype villagers.
static func villagers() -> Array[SearchStyle]:
	var none: Array[Pattern.Type] = []
	return [
		SearchStyle.new("best", 0, 0.0, 0.0, none, 0.0, 0.0),
		SearchStyle.new("trios", 0, 0.0, 0.0, TRIOS, LIKING, 0.0),
		SearchStyle.new("pairs", 0, 0.0, 0.0, PAIRS, LIKING, 0.0),
		SearchStyle.new("chains", 0, 0.0, 0.0, CHAINS, LIKING, 0.0),
		SearchStyle.new("bombs", 0, 0.0, 0.0, BOMBS, LIKING, 0.0),
		SearchStyle.new("second", 1, 0.0, 0.1, none, 0.0, 0.0),
		SearchStyle.new("third", 2, 0.0, 0.1, none, 0.0, 0.0),
		SearchStyle.new("careless", 0, 0.3, 0.2, none, 0.0, 0.0),
		SearchStyle.new("loose", 0, 0.5, 0.3, none, 0.0, 0.0),
		SearchStyle.new("helpful", 0, 0.0, 0.0, none, 0.0, COOPERATION),
		SearchStyle.new("spiteful", 0, 0.0, 0.0, none, 0.0, -COOPERATION),
		SearchStyle.new("helpful_chains", 0, 0.0, 0.0, CHAINS, LIKING, COOPERATION),
	]


## Returns the total variation distance between two distributions over the same outcomes.
static func distance(first: PackedFloat64Array, second: PackedFloat64Array) -> float:
	var total: float = 0.0
	for index: int in first.size():
		total += absf(first[index] - second[index])
	return total / 2.0


# Plays every villager in `chosen` and writes the reports; returns the exit code.
func _run(chosen: Array[SearchStyle], deals: int, first_seed: int, out: String) -> int:
	var lines: PackedStringArray = PackedStringArray([SearchStyleReport.header()])
	var hand_lines: PackedStringArray = PackedStringArray()
	var all_shares: Array[PackedFloat64Array] = []
	var faults: int = 0
	print(lines[0])
	for villager: SearchStyle in chosen:
		var started: int = Time.get_ticks_msec()
		var match_play: SearchStrengthMatch = _match()
		var player: SearchStylePlayer = _player(villager, match_play)
		var partner: SearchStylePlayer = player
		match_play.decide_a = player.decide
		if _partner != null:
			partner = _player(_partner, match_play)
			match_play.decide_a = _seated.bind(player, partner)
		for deal_seed: int in range(first_seed, first_seed + deals):
			match_play.play_deal(deal_seed)
		if partner != player:
			faults += partner.differences + partner.refused
		var seconds: float = (Time.get_ticks_msec() - started) / MSEC_PER_SEC
		var settings: Array = _settings(villager, deals, first_seed)
		lines.append(SearchStyleReport.row(player, match_play, settings, first_seed, seconds))
		print(lines[-1])
		all_shares.append(player.type_shares())
		hand_lines.append_array(_hand_lines(villager.name, player.accuracy, hand_lines.is_empty()))
		faults += match_play.illegal + player.differences + player.refused
	_print_distances(chosen, all_shares)
	print("\n".join(hand_lines))
	return 0 if faults == 0 and _save(out, lines, hand_lines) else 1


# The run's settings in the report's order, from the deals to the model's size.
func _settings(villager: SearchStyle, deals: int, first_seed: int) -> Array:
	var settings: Array = [deals, first_seed, _halving.x, _halving.y, _halving.z, _margin]
	settings.append_array(Array(_inference))
	settings.append(_against)
	settings.append(_partner.name if _partner != null else villager.name)
	settings.append(_wild)
	settings.append_array(_habits.settings())
	return settings


func _player(villager: SearchStyle, match_play: SearchStrengthMatch) -> SearchStylePlayer:
	var player: SearchStylePlayer = SearchStylePlayer.new(
		_native, villager, _halving, _margin, _inference, match_play.decide.bind(false), _check
	)
	player.habits = _habits
	return player


# A stock Expert's config for side A, whose search seed and weights the ranking uses, and
# side B's tier by name with its habit as its type bias.
func _match() -> SearchStrengthMatch:
	var side_b: BotConfig = BotConfig.new(
		BotConfig.DEFAULT_WEIGHTS, SearchStrengthMatch.OPPONENTS[_against]
	)
	side_b.type_bias = _habits.their_bias()
	var match_play: SearchStrengthMatch = SearchStrengthMatch.new(
		_native, BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT), side_b, 0
	)
	match_play.wild = _wild
	return match_play


# Side A's play with a partner: the landlord's seat and the tested peasant seat go to
# `tested`, the other peasant seat to `partner`. A's config carries the deal's seed.
func _seated(
	round_state: RoundState,
	table: SeatRules,
	config: BotConfig,
	tested: SearchStylePlayer,
	partner: SearchStylePlayer
) -> BotPlay:
	var seat: int = round_state.seat_to_act()
	if (
		seat == SearchStrengthMatch.LANDLORD
		or seat == SearchStylePlayer.tested_seat(config.search_seed)
	):
		return tested.decide(round_state, table, config)
	return partner.decide(round_state, table, config)


# Candidate deals per deal kept, the doubt, the partial factor, the pool and the cutoff, as
# SearchRanking reads them; the partial factor is the doubt unless given.
static func _inference_of(options: ToolOptions) -> PackedFloat64Array:
	var doubt: float = options.number("doubt", 1.0, 0.0, 1.0)
	return PackedFloat64Array(
		[
			options.integer("oversample", 0, 0),
			doubt,
			options.number("partial", doubt, 0.0, 1.0),
			options.integer("pool", 0, 0),
			options.number("cutoff", 0.0, 0.0, 1.0),
		]
	)


# Writes the villagers' rows to `out` and the hand distances next to it.
static func _save(out: String, lines: PackedStringArray, hand_lines: PackedStringArray) -> bool:
	var hands_out: String = out.get_basename() + HANDS_SUFFIX + "." + out.get_extension()
	return (
		ToolFiles.write(out, "\n".join(lines) + "\n") == OK
		and ToolFiles.write(hands_out, "\n".join(hand_lines) + "\n") == OK
	)


# The villagers named `wanted`, or all of them.
static func _chosen(options: ToolOptions, wanted: String) -> Array[SearchStyle]:
	var found: Array[SearchStyle] = []
	for villager: SearchStyle in villagers():
		if wanted == ALL or wanted == villager.name:
			found.append(villager)
	if found.is_empty():
		options.refuse("--villager and --partner take a prototype's name, not '%s'." % wanted)
	return found


# `chosen`, each with the traits --band, --liking and --cooperation give in place of its own.
static func _retuned(options: ToolOptions, chosen: Array[SearchStyle]) -> Array[SearchStyle]:
	var found: Array[SearchStyle] = []
	for villager: SearchStyle in chosen:
		var liking: float = float(Array(villager.liking).max())
		found.append(
			villager.retuned(
				options.number("band", villager.band, 0.0, 1.0),
				options.number("liking", liking, 0.0, 1.0),
				options.number("cooperation", villager.cooperation, -1.0, 1.0)
			)
		)
	return found


# The accuracy rows for `villager_name`, headed when `with_head`.
static func _hand_lines(
	villager_name: String, accuracy: SearchHandAccuracy, with_head: bool
) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var rows: PackedStringArray = accuracy.lines()
	if with_head:
		found.append("villager," + rows[0])
	for row: String in rows.slice(1):
		found.append(villager_name + "," + row)
	return found


static func _print_distances(
	villagers_played: Array[SearchStyle], all_shares: Array[PackedFloat64Array]
) -> void:
	if villagers_played.size() < 2:
		return
	print("\nTotal variation distance between hand-type shares:")
	var heading: PackedStringArray = PackedStringArray(["%-9s" % ""])
	for villager: SearchStyle in villagers_played:
		heading.append("%9s" % villager.name)
	print(" ".join(heading))
	for row: int in villagers_played.size():
		var cells: PackedStringArray = PackedStringArray(["%-9s" % villagers_played[row].name])
		for column: int in villagers_played.size():
			cells.append("%9.3f" % distance(all_shares[row], all_shares[column]))
		print(" ".join(cells))
