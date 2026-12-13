extends SceneTree
## Measures how villagers who choose from a ranking of every play differ: for each prototype
## villager, plays seeded duplicate deals between side A, that villager deciding by the
## native search's ranking and its own traits, and side B, Medium, Hard or a stock Expert
## searched natively. Writes one CSV row per villager and prints the distance between every
## two villagers' hand-type shares.
## The ranking deals the unseen cards uniformly, or by how well they explain the plays so far
## under --oversample, --doubt and --partial; each ranked decision's deals are compared with
## the true hands, and the distances by stage of the game go to a second CSV beside --out.
## Exits 1 on an illegal action, a ranking the native search refuses, a first round that
## differs from GDScript under --check, or when the extension does not load.

const USAGE: String = (
	"search_styles.gd -- [--deals N] [--seed S] [--villager NAME|all] [--budget N]"
	+ " [--first N] [--keep N] [--margin F] [--oversample N] [--doubt F] [--partial F]"
	+ " [--against medium|hard|expert] [--wild N] [--check N] [--extension PATH] [--out PATH]"
)
const DEFAULT_EXTENSION: String = "native/search_gd/search_gd.gdextension"
const DEFAULT_OUT: String = "reports/search_styles.csv"
## Added to the report's name for the hand distances by stage of the game.
const HANDS_SUFFIX: String = "_hands"
const ALL: String = "all"
## Worth a liked hand type adds to a play's win estimate.
const LIKING: float = 0.3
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
const CSV_HEAD: String = (
	"villager,slot,wobble,band,liked,liking,deals,seed,budget,first,keep,margin,oversample,"
	+ "doubt,partial,against,wild,"
	+ "games,wins,win_rate,std_error,landlord_win_rate,peasant_win_rate,ranked,rollouts_mean,"
	+ "prep_ms_mean,prep_ms_p95,prep_ms_max,native_ms_mean,native_ms_p95,native_ms_max,"
	+ "lead_legal_median,lead_legal_p95,lead_legal_max,follow_legal_median,follow_legal_p95,"
	+ "follow_legal_max,lead_plays_median,lead_plays_p95,lead_plays_max,follow_plays_median,"
	+ "follow_plays_p95,follow_plays_max,top_taken,top_dropped,policy_taken,expert_same,"
	+ "liked_leads,liked_lead_share"
)
const CSV_TAIL: String = (
	"partner_uniform,partner_inferred,opponent_uniform,opponent_inferred,distinct_share,"
	+ "checked,differences,refused,illegal,seconds"
)
const P95: float = 0.95
const MEDIAN: float = 0.5
const MSEC_PER_SEC: float = 1000.0


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	var deals: int = options.integer("deals", 20, 1)
	var first_seed: int = options.integer("seed", 0, 0)
	var halving: Vector3i = Vector3i(
		options.integer("budget", 1000, 1),
		options.integer("first", 4, 1),
		options.integer("keep", 2, 1)
	)
	var margin: float = options.number("margin", BotConfig.DEFAULT_WEIGHTS.expert_margin, 0.0, 1.0)
	var inference: PackedFloat64Array = _inference(options)
	var against: String = options.text("against", "hard")
	if not SearchStrengthMatch.OPPONENTS.has(against):
		options.refuse("--against takes medium, hard or expert, not '%s'." % against)
	var check: int = options.integer("check", 0, 0)
	var wild: int = options.integer("wild", 0, 0, TournamentRun.MAX_WILD)
	var extension: String = options.path("extension", DEFAULT_EXTENSION)
	var out: String = options.path("out", DEFAULT_OUT)
	var chosen: Array[SearchStyle] = _chosen(options, options.text("villager", ALL))
	if options.failed():
		quit(2)
		return
	var native: Object = SearchStrengthMatch.load_native(extension)
	if native == null:
		quit(1)
		return
	var lines: PackedStringArray = PackedStringArray([_header()])
	var all_shares: Array[PackedFloat64Array] = []
	var faults: int = 0
	print(lines[0])
	var settings: Array = [deals, first_seed, halving.x, halving.y, halving.z, margin]
	settings.append_array(Array(inference))
	settings.append_array([against, wild])
	var hand_lines: PackedStringArray = PackedStringArray()
	for villager: SearchStyle in chosen:
		var started: int = Time.get_ticks_msec()
		var match_play: SearchStrengthMatch = _match(native, against, wild)
		var player: SearchStylePlayer = SearchStylePlayer.new(
			native, villager, halving, margin, inference, match_play.decide.bind(false), check
		)
		match_play.decide_a = player.decide
		for deal_seed: int in range(first_seed, first_seed + deals):
			match_play.play_deal(deal_seed)
		var seconds: float = (Time.get_ticks_msec() - started) / MSEC_PER_SEC
		lines.append(_row(player, match_play, settings, seconds))
		print(lines[-1])
		all_shares.append(player.type_shares())
		hand_lines.append_array(_hand_lines(villager.name, player.accuracy, hand_lines.is_empty()))
		faults += match_play.illegal + player.differences + player.refused
	_print_distances(chosen, all_shares)
	print("\n".join(hand_lines))
	quit(0 if faults == 0 and _save(out, lines, hand_lines) else 1)


## Returns the prototype villagers.
static func villagers() -> Array[SearchStyle]:
	var none: Array[Pattern.Type] = []
	return [
		SearchStyle.new("best", 0, 0.0, 0.0, none, 0.0),
		SearchStyle.new("trios", 0, 0.0, 0.0, TRIOS, LIKING),
		SearchStyle.new("pairs", 0, 0.0, 0.0, PAIRS, LIKING),
		SearchStyle.new("chains", 0, 0.0, 0.0, CHAINS, LIKING),
		SearchStyle.new("bombs", 0, 0.0, 0.0, BOMBS, LIKING),
		SearchStyle.new("second", 1, 0.0, 0.1, none, 0.0),
		SearchStyle.new("third", 2, 0.0, 0.1, none, 0.0),
		SearchStyle.new("careless", 0, 0.3, 0.2, none, 0.0),
		SearchStyle.new("loose", 0, 0.5, 0.3, none, 0.0),
	]


## Returns the total variation distance between two distributions over the same outcomes.
static func distance(first: PackedFloat64Array, second: PackedFloat64Array) -> float:
	var total: float = 0.0
	for index: int in first.size():
		total += absf(first[index] - second[index])
	return total / 2.0


## Returns the value below which `share` of `values` fall, by the nearest rank; 0 for none.
static func quantile(values: Array, share: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array = values.duplicate()
	sorted.sort()
	return float(sorted[clampi(ceili(share * sorted.size()) - 1, 0, sorted.size() - 1)])


# Candidate deals per deal kept, the doubt and the partial factor, as SearchRanking reads
# them; the partial factor is the doubt unless given.
static func _inference(options: ToolOptions) -> PackedFloat64Array:
	var doubt: float = options.number("doubt", 1.0, 0.0, 1.0)
	return PackedFloat64Array(
		[options.integer("oversample", 0, 0), doubt, options.number("partial", doubt, 0.0, 1.0)]
	)


# Writes the villagers' rows to `out` and the hand distances next to it.
static func _save(out: String, lines: PackedStringArray, hand_lines: PackedStringArray) -> bool:
	var hands_out: String = out.get_basename() + HANDS_SUFFIX + "." + out.get_extension()
	return (
		ToolFiles.write(out, "\n".join(lines) + "\n") == OK
		and ToolFiles.write(hands_out, "\n".join(hand_lines) + "\n") == OK
	)


# A stock Expert's config for side A, whose search seed and weights the ranking uses, and
# side B's tier by name.
static func _match(native: Object, against: String, wild: int) -> SearchStrengthMatch:
	var match_play: SearchStrengthMatch = SearchStrengthMatch.new(
		native,
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT),
		BotConfig.new(BotConfig.DEFAULT_WEIGHTS, SearchStrengthMatch.OPPONENTS[against]),
		0
	)
	match_play.wild = wild
	return match_play


static func _chosen(options: ToolOptions, wanted: String) -> Array[SearchStyle]:
	var found: Array[SearchStyle] = []
	for villager: SearchStyle in villagers():
		if wanted == ALL or wanted == villager.name:
			found.append(villager)
	if found.is_empty():
		options.refuse("--villager takes all or a prototype's name, not '%s'." % wanted)
	return found


static func _header() -> String:
	var names: PackedStringArray = PackedStringArray([CSV_HEAD])
	for type_name: String in Pattern.Type.keys():
		names.append("share_" + type_name.to_lower())
	names.append(CSV_TAIL)
	return ",".join(names)


static func _row(
	player: SearchStylePlayer, played: SearchStrengthMatch, settings: Array, seconds: float
) -> String:
	var style: SearchStyle = player.style
	var liked: PackedStringArray = PackedStringArray()
	for type: int in style.liking.size():
		if style.liking[type] != 0.0:
			var type_name: String = Pattern.Type.keys()[type]
			liked.append(type_name.to_lower())
	var values: Array = [style.name, style.slot, style.wobble, style.band, "+".join(liked)]
	values.append(Array(style.liking).max())
	values.append_array(settings)
	(
		values
		. append_array(
			[
				played.games,
				played.wins,
				"%.4f" % _rate(played.wins, played.games),
				"%.4f" % played.standard_error(),
				"%.4f" % _rate(played.landlord_wins, played.landlord_games),
				"%.4f" % _rate(played.peasant_wins, played.peasant_games),
				player.ranked,
				"%.1f" % _mean(Array(player.rollouts)),
			]
		)
	)
	for times: PackedFloat64Array in [player.prep_ms, player.native_ms]:
		values.append_array(_spread(Array(times), "%.3f"))
	for counts: PackedInt32Array in [
		player.lead_legal, player.follow_legal, player.lead_plays, player.follow_plays
	]:
		values.append_array(
			[quantile(Array(counts), MEDIAN), quantile(Array(counts), P95), _top(Array(counts))]
		)
	values.append("%.4f" % _rate(player.top_taken, player.ranked))
	values.append("%.4f" % _rate(player.top_dropped, player.ranked))
	values.append("%.4f" % _rate(player.policy_taken, player.ranked))
	values.append("%.4f" % _rate(player.expert_same, player.ranked))
	values.append(player.liked_offered)
	values.append("%.4f" % _rate(player.liked_taken, player.liked_offered))
	for share: float in player.type_shares():
		values.append("%.4f" % share)
	var accuracy: SearchHandAccuracy = player.accuracy
	for relation: int in [SearchHandAccuracy.PARTNER, SearchHandAccuracy.OPPONENT]:
		for dealing: int in [SearchHandAccuracy.UNIFORM, SearchHandAccuracy.INFERRED]:
			values.append("%.4f" % accuracy.mean(dealing, relation))
	values.append("%.4f" % accuracy.distinct_share())
	values.append_array([player.checked, player.differences, player.refused, played.illegal])
	values.append("%.1f" % seconds)
	var cells: PackedStringArray = PackedStringArray()
	for value: Variant in values:
		cells.append(str(value))
	return ",".join(cells)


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


# Mean, 95th percentile and largest of `values`, each formatted with `format`.
static func _spread(values: Array, format: String) -> Array:
	return [format % _mean(values), format % quantile(values, P95), format % _top(values)]


static func _mean(values: Array) -> float:
	var total: float = 0.0
	for value: Variant in values:
		total += float(value)
	return total / values.size() if not values.is_empty() else 0.0


static func _top(values: Array) -> float:
	return float(values.max()) if not values.is_empty() else 0.0


static func _rate(count: int, total: int) -> float:
	return float(count) / total if total > 0 else 0.0
