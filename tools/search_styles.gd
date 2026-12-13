extends SceneTree
## Measures how villagers who choose from a ranking of their plays differ: for each villager,
## plays seeded duplicate deals between side A, that villager deciding as the game decides
## through PlayRanking and PlayChoice, and side B, Medium, Hard or a stock Expert deciding
## through PlayRanker. Writes one CSV row per villager and prints the distance between every
## two villagers' hand-type shares. A villager is a prototype of the tier --tier names, or a
## family's real config with --family ID.
## Each ranked decision's deals are compared with the true hands, and the distances by stage
## of the game go to a second CSV beside --out. With --partner NAME, A's two peasants are the
## villager under test and NAME, the villager taking the first peasant seat on even deals and
## the second on odd. --liking and --room replace those traits of the villagers under test;
## the ranking settings replace the game's for side A.
## Exits 1 on an illegal action, a ranking the native search refuses, a first round that
## differs from GDScript under --check, or when the extension does not load.

const USAGE: String = (
	"search_styles.gd -- [--deals N] [--seed S] [--villager NAME|all] [--family ID]"
	+ " [--partner NAME] [--tier easy|medium|hard|expert] [--liking F] [--room F]"
	+ " [--budget N] [--first N] [--keep N] [--margin F] [--oversample N] [--doubt F]"
	+ " [--partial F] [--pool N] [--against medium|hard|expert] [--wild N] [--check N]"
	+ " [--extension PATH] [--out PATH]"
)
const DEFAULT_EXTENSION: String = "native_search.gdextension"
const DEFAULT_OUT: String = "reports/search_styles.csv"
## Added to the report's name for the hand distances by stage of the game.
const HANDS_SUFFIX: String = "_hands"
const ALL: String = "all"
## Win-rate points a prototype adds to a play of a type it likes.
const LIKING: float = 0.3
## A helpful prototype's room weight, the table's highest.
const ROOM: float = 0.1
## A spiteful prototype's grudge, and its memory of every seat, which turn its room weight
## almost all the way to spite.
const SPITE_GRUDGE: float = 1000.0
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
var _weights: BotWeights
var _against: String
var _wild: int
var _check: int
var _partner: SearchStyle = null


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	var deals: int = options.integer("deals", 20, 1)
	var first_seed: int = options.integer("seed", 0, 0)
	_weights = SearchStrengthMatch.ranking_weights(options)
	_against = options.text("against", "hard")
	if not SearchStrengthMatch.OPPONENTS.has(_against):
		options.refuse("--against takes medium, hard or expert, not '%s'." % _against)
	var tier_name: String = options.text("tier", "expert")
	if not TournamentRun.CONFIGS.has(tier_name):
		options.refuse("--tier takes easy, medium, hard or expert, not '%s'." % tier_name)
	var tier: BotConfig.Tier = BotConfig.Tier.EXPERT
	if TournamentRun.CONFIGS.has(tier_name):
		tier = TournamentRun.CONFIGS[tier_name]
	_check = options.integer("check", 0, 0)
	_wild = options.integer("wild", 0, 0, TournamentRun.MAX_WILD)
	var extension: String = options.path("extension", DEFAULT_EXTENSION)
	var out: String = options.path("out", DEFAULT_OUT)
	var chosen: Array[SearchStyle] = _chosen_villagers(options, tier)
	if options.has("partner"):
		var named: Array[SearchStyle] = _chosen(options, options.text("partner"), tier)
		_partner = named[0] if named.size() == 1 else null
	if options.failed():
		quit(2)
		return
	_native = SearchStrengthMatch.load_native(extension)
	if _native == null:
		quit(1)
		return
	quit(_run(chosen, deals, first_seed, out))


## Returns the prototype villagers of `tier`, playing by `weights`.
static func villagers(tier: BotConfig.Tier, weights: BotWeights) -> Array[SearchStyle]:
	var none: Array[Pattern.Type] = []
	var spiteful: BotConfig = _prototype(tier, weights, none, 0.0)
	spiteful.grudge = SPITE_GRUDGE
	spiteful.memory = PackedFloat32Array([1.0, 1.0, 1.0])
	return [
		SearchStyle.new("best", _prototype(tier, weights, none, 0.0)),
		SearchStyle.new("trios", _prototype(tier, weights, TRIOS, 0.0)),
		SearchStyle.new("pairs", _prototype(tier, weights, PAIRS, 0.0)),
		SearchStyle.new("chains", _prototype(tier, weights, CHAINS, 0.0)),
		SearchStyle.new("bombs", _prototype(tier, weights, BOMBS, 0.0)),
		SearchStyle.new("helpful", _prototype(tier, weights, none, ROOM)),
		SearchStyle.new("spiteful", spiteful),
		SearchStyle.new("helpful_chains", _prototype(tier, weights, CHAINS, ROOM)),
	]


## Returns the villager of the family `family_id` as a run seats it with no drift, playing
## by `weights`, or null when the village has no such family.
static func family(family_id: String, weights: BotWeights) -> SearchStyle:
	var found: FamilyDef = RunDefaults.VILLAGE.family(family_id)
	if found == null:
		return null
	var config: BotConfig = BotConfig.from_personality(found.personality)
	config.weights = weights
	return SearchStyle.new(family_id, config)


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
		var player: SearchStylePlayer = SearchStylePlayer.new(_native, villager, _check)
		var partner: SearchStylePlayer = player
		match_play.decide_a = player.decide
		if _partner != null:
			partner = SearchStylePlayer.new(_native, _partner, _check)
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


# The run's settings in the report's order, from the deals to the wild ranks.
func _settings(villager: SearchStyle, deals: int, first_seed: int) -> Array:
	var weights: BotWeights = villager.config.weights
	var settings: Array = [deals, first_seed, weights.rank_budget, weights.rank_first]
	settings.append_array([weights.rank_keep, weights.expert_margin])
	settings.append_array(Array(PlayRanker.inference(villager.config)))
	settings.append(_against)
	settings.append(_partner.name if _partner != null else villager.name)
	settings.append(_wild)
	return settings


# Side A's config, whose search seed the villagers take, and side B's stock tier by name.
func _match() -> SearchStrengthMatch:
	var match_play: SearchStrengthMatch = SearchStrengthMatch.new(
		_native,
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT),
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, SearchStrengthMatch.OPPONENTS[_against]),
		0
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


# Writes the villagers' rows to `out` and the hand distances next to it.
static func _save(out: String, lines: PackedStringArray, hand_lines: PackedStringArray) -> bool:
	var hands_out: String = out.get_basename() + HANDS_SUFFIX + "." + out.get_extension()
	return (
		ToolFiles.write(out, "\n".join(lines) + "\n") == OK
		and ToolFiles.write(hands_out, "\n".join(hand_lines) + "\n") == OK
	)


# The villagers --family or --villager name, with --liking and --room in place of their own.
func _chosen_villagers(options: ToolOptions, tier: BotConfig.Tier) -> Array[SearchStyle]:
	var found: Array[SearchStyle] = []
	if options.has("family"):
		var named: SearchStyle = family(options.text("family"), _weights)
		if named == null:
			options.refuse("--family takes a family's id, not '%s'." % options.text("family"))
			return found
		found.append(named)
	else:
		found = _chosen(options, options.text("villager", ALL), tier)
	var tuned: Array[SearchStyle] = []
	for villager: SearchStyle in found:
		var size: float = options.number("liking", -1.0, 0.0, 1.0)
		tuned.append(villager.retuned(size, options.number("room", -1.0, 0.0, 1.0)))
	return tuned


# The prototypes named `wanted`, or all of them; a family's id names its villager.
func _chosen(options: ToolOptions, wanted: String, tier: BotConfig.Tier) -> Array[SearchStyle]:
	var found: Array[SearchStyle] = []
	for villager: SearchStyle in villagers(tier, _weights):
		if wanted == ALL or wanted == villager.name:
			found.append(villager)
	var named: SearchStyle = family(wanted, _weights)
	if found.is_empty() and named != null:
		found.append(named)
	if found.is_empty():
		options.refuse(
			"--villager and --partner take a prototype's or a family's name, not '%s'." % wanted
		)
	return found


static func _prototype(
	tier: BotConfig.Tier, weights: BotWeights, liked: Array[Pattern.Type], room: float
) -> BotConfig:
	var config: BotConfig = BotConfig.new(weights, tier)
	config.room = room
	if not liked.is_empty():
		config.liking.resize(Pattern.Type.size())
		for type: Pattern.Type in liked:
			config.liking[type] = LIKING
	return config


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
