extends SceneTree
## Measures how strongly an Expert plays with a larger search: plays seeded duplicate deals
## between side A, an Expert whose samples, candidates and margin may be changed, and side B,
## Hard or a stock Expert, then prints and writes one CSV row of A's results. Searches run
## through the native extension, loaded by path. Exits 1 on an illegal action, a native
## result that differs from GDScript under --check, or when the extension does not load.

const USAGE: String = (
	"search_strength.gd -- [--deals N] [--seed S] [--samples N] [--candidates N]"
	+ " [--margin F] [--against hard|expert] [--wild N] [--big-bombs] [--check N]"
	+ " [--extension PATH] [--out PATH]"
)
const DEFAULT_EXTENSION: String = "native/search_gd/search_gd.gdextension"
const DEFAULT_OUT: String = "reports/search_strength.csv"
const NATIVE_CLASS: String = "NativeSearch"
## Side B's choices, by name.
const OPPONENTS: Dictionary[String, BotConfig.Tier] = {
	"hard": BotConfig.Tier.HARD,
	"expert": BotConfig.Tier.EXPERT,
}
const CSV_HEADER: String = (
	"deals,seed,samples,candidates,margin,against,wild,big_bombs,games,wins,win_rate,"
	+ "std_error,landlord_win_rate,peasant_win_rate,searched,overturned,prep_ms,native_ms,"
	+ "checked,differences,illegal,seconds"
)
## Fewest candidates a search weighs: the policy's play and one other.
const MIN_CANDIDATES: int = 2
const USEC_PER_MSEC: float = 1000.0
const MSEC_PER_SEC: float = 1000.0


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	var stock: BotWeights = BotConfig.DEFAULT_WEIGHTS
	var deals: int = options.integer("deals", 100, 1)
	var first_seed: int = options.integer("seed", 0, 0)
	var weights: BotWeights = stock.duplicate() as BotWeights
	weights.expert_samples = options.integer("samples", stock.expert_samples, 1)
	weights.expert_candidates = options.integer(
		"candidates", stock.expert_candidates, MIN_CANDIDATES
	)
	weights.expert_margin = options.number("margin", stock.expert_margin, 0.0, 1.0)
	var against: String = options.text("against", "hard")
	if not OPPONENTS.has(against):
		options.refuse("--against takes hard or expert, not '%s'." % against)
	var check: int = options.integer("check", 0, 0)
	var extension: String = options.path("extension", DEFAULT_EXTENSION)
	var out: String = options.path("out", DEFAULT_OUT)
	var wild: int = options.integer("wild", 0, 0, TournamentRun.MAX_WILD)
	if options.failed():
		quit(2)
		return
	var native: Object = _load_native(extension)
	if native == null:
		quit(1)
		return
	var side_a: BotConfig = BotConfig.new(weights, BotConfig.Tier.EXPERT)
	var side_b: BotConfig = BotConfig.new(stock, OPPONENTS[against])
	var match_play: SearchStrengthMatch = SearchStrengthMatch.new(native, side_a, side_b, check)
	match_play.wild = wild
	match_play.big_bombs = options.has("big-bombs")
	var started: int = Time.get_ticks_msec()
	for deal_seed: int in range(first_seed, first_seed + deals):
		match_play.play_deal(deal_seed)
	var seconds: float = (Time.get_ticks_msec() - started) / MSEC_PER_SEC
	var settings: Array = [deals, first_seed, weights.expert_samples, weights.expert_candidates]
	settings.append_array([weights.expert_margin, against, wild, match_play.big_bombs])
	var row: String = _row(settings, match_play, seconds)
	print(CSV_HEADER)
	print(row)
	var saved: bool = ToolFiles.write(out, CSV_HEADER + "\n" + row + "\n") == OK
	var faults: int = match_play.illegal + match_play.differences
	quit(0 if faults == 0 and saved else 1)


static func _load_native(extension: String) -> Object:
	var status: GDExtensionManager.LoadStatus = GDExtensionManager.load_extension(extension)
	var loaded: bool = (
		status in [GDExtensionManager.LOAD_STATUS_OK, GDExtensionManager.LOAD_STATUS_ALREADY_LOADED]
	)
	if not loaded or not ClassDB.class_exists(NATIVE_CLASS):
		printerr("Can't load %s (status %d)" % [extension, status])
		return null
	return ClassDB.instantiate(NATIVE_CLASS)


static func _row(settings: Array, played: SearchStrengthMatch, seconds: float) -> String:
	var searched: int = maxi(played.searched, 1)
	var values: Array = settings.duplicate()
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
				played.searched,
				played.overturned,
				"%.3f" % (played.prep_usec / USEC_PER_MSEC / searched),
				"%.3f" % (played.native_usec / USEC_PER_MSEC / searched),
				played.checked,
				played.differences,
				played.illegal,
				"%.1f" % seconds,
			]
		)
	)
	var cells: PackedStringArray = PackedStringArray()
	for value: Variant in values:
		cells.append(str(value))
	return ",".join(cells)


static func _rate(count: int, total: int) -> float:
	return float(count) / total if total > 0 else 0.0
