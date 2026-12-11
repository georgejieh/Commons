class_name BrigadeNotices
extends RefCounted
## Which brigade notice hangs on the desk for a deal (DreadDressing posts it): three
## stretches of a run, each a pool of notices told apart by what they say, plain and
## welcome early, a notch wrong in the middle Years and further wrong in the last. Each run
## posts its pools in an order of its own, drawn from its seed, so a resumed table posts
## what it posted before and two runs read differently.

## Where the Years at which the brigade notice turns a notch wrong are set.
const HORROR: HorrorConfig = preload("res://data/horror/horror_config.tres")
## The brigade notice changes with every deal: this many notices for each stretch of a
## run, a multiple of a Set's most rounds so a Set's notices never straddle two passes.
const NOTICES: int = 12
## The stretches of a run, by the keys' middle part: plain and welcome, a notch wrong,
## further wrong.
const STRETCHES: Array[String] = ["early", "mid", "late"]
## The notice on the paper before the table posts its own, and the one the fit is laid by.
const FIRST_NOTICE: String = "dread.notice.early.0"


## The key of the notice the brigade posts for a deal of the run started from run_seed:
## from its stretch's pool, in an order the run's seed sets, each notice once before any
## comes again; another order for each pass through the pool. A Set takes a Set's most
## rounds of the order whether it plays them all or not, so a resumed table posts the
## notice it posted before. Dressing only: no game stream is drawn from.
static func key(run_seed: int, year: int, set_index: int, round_index: int) -> String:
	var stretch: int = stretch_of(year, set_index)
	var rounds: int = SetConfig.DEFAULT_PARAMS.max_rounds
	var slot: int = _sets_before(stretch, year, set_index) * rounds
	slot += clampi(round_index, 0, rounds - 1)
	@warning_ignore("integer_division")
	var cycle: int = slot / NOTICES
	var order: Array[int] = _order(run_seed, stretch, cycle)
	# A pass never opens on the notice the last one closed on.
	var closed: int = _order(run_seed, stretch, cycle - 1)[NOTICES - 1] if cycle > 0 else -1
	if order[0] == closed:
		order[0] = order[1]
		order[1] = closed
	return "dread.notice.%s.%d" % [STRETCHES[stretch], order[slot % NOTICES]]


## The stretch a Set's notices come from, an index into STRETCHES: plain and welcome in a
## run's early Years, a notch wrong in the middle ones and further wrong in the last; a
## Year's boss Quota posts from the stretch after its Year's.
static func stretch_of(year: int, set_index: int) -> int:
	var stretch: int = 2
	if year <= HORROR.notice_early_until:
		stretch = 0
	elif year <= HORROR.notice_mid_until:
		stretch = 1
	if set_index == SetConfig.SETS_PER_YEAR - 1:
		stretch += 1
	return mini(stretch, STRETCHES.size() - 1)


## Every key of every stretch's pool.
static func keys() -> Array[String]:
	var found: Array[String] = []
	for stretch: String in STRETCHES:
		for index: int in NOTICES:
			found.append("dread.notice.%s.%d" % [stretch, index])
	return found


## Of every pool's notices, the key of the one that wraps tallest in font at px within
## measure, the wider of two as tall.
static func tallest(font: Font, px: int, measure: float) -> String:
	var best: String = FIRST_NOTICE
	var most: Vector2 = Vector2(-1.0, -1.0)
	for each: String in keys():
		var text: String = TranslationServer.translate(each)
		var extent: Vector2 = font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, measure, px
		)
		if extent.y > most.y or (is_equal_approx(extent.y, most.y) and extent.x > most.x):
			best = each
			most = extent
	return best


## The Sets of the run before year's set_index whose notices come from stretch.
static func _sets_before(stretch: int, year: int, set_index: int) -> int:
	var count: int = 0
	for set_number: int in (year - 1) * SetConfig.SETS_PER_YEAR + set_index:
		@warning_ignore("integer_division")
		var year_of: int = set_number / SetConfig.SETS_PER_YEAR + 1
		var earlier: int = stretch_of(year_of, set_number % SetConfig.SETS_PER_YEAR)
		count += 1 if earlier == stretch else 0
	return count


## A stretch's pool shuffled for one pass, by a stream of its own seeded from the run's
## seed, the stretch and the pass.
static func _order(run_seed: int, stretch: int, cycle: int) -> Array[int]:
	var stream: RandomNumberGenerator = RandomNumberGenerator.new()
	stream.seed = hash([run_seed, stretch, cycle])
	var order: Array[int] = []
	for index: int in NOTICES:
		order.append(index)
	for index: int in range(NOTICES - 1, 0, -1):
		var other: int = stream.randi_range(0, index)
		var held: int = order[index]
		order[index] = order[other]
		order[other] = held
	return order
