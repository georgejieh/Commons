class_name BrigadeNotices
extends RefCounted
## Chooses which brigade notice hangs on the desk for a deal (DreadDressing posts it). A run
## has three stretches, each a pool of notices: plain and welcome early, a notch wrong in the
## middle Years, further wrong in the last. Each run orders its pools from its seed, so a
## resumed table posts the same notices.

## Horror data holding the Years at which the notices turn a notch wrong.
const HORROR: HorrorConfig = preload("res://data/horror/horror_config.tres")
## Notices per stretch; a multiple of a Set's maximum rounds so a Set's notices never span
## two passes.
const NOTICES: int = 12
## Stretches of a run, as the middle part of the notice keys.
const STRETCHES: Array[String] = ["early", "mid", "late"]
## The notice on the paper before the table posts its own; also the one the layout is fitted by.
const FIRST_NOTICE: String = "dread.notice.early.0"


## Key of the notice for a deal in the run seeded with `run_seed`. Notices come from the
## stretch's pool in an order set by the seed, each once before any repeats, in a new order
## for each pass. A Set takes its rounds from that order whether or not it plays them all, so
## a resumed table posts the same notice. Draws from no game stream.
static func key(run_seed: int, year: int, set_index: int, round_index: int) -> String:
	var stretch: int = stretch_of(year, set_index)
	var rounds: int = SetConfig.DEFAULT_PARAMS.max_rounds
	var slot: int = _sets_before(stretch, year, set_index) * rounds
	slot += clampi(round_index, 0, rounds - 1)
	@warning_ignore("integer_division")
	var cycle: int = slot / NOTICES
	var order: Array[int] = _order(run_seed, stretch, cycle)
	# A pass never opens on the notice the previous pass closed on.
	var previous_last: int = _order(run_seed, stretch, cycle - 1)[NOTICES - 1] if cycle > 0 else -1
	if order[0] == previous_last:
		order[0] = order[1]
		order[1] = previous_last
	return "dread.notice.%s.%d" % [STRETCHES[stretch], order[slot % NOTICES]]


## Index into STRETCHES of the stretch a Set's notices come from: early, middle or late Years;
## a Year's boss Quota takes the next stretch.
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


## Key of the notice that wraps tallest in `font` at `px` within `measure` width; of equal
## height, the wider one.
static func tallest(font: Font, px: int, measure: float) -> String:
	var best_key: String = FIRST_NOTICE
	var tallest_size: Vector2 = Vector2(-1.0, -1.0)
	for notice_key: String in keys():
		var text: String = TranslationServer.translate(notice_key)
		var text_size: Vector2 = font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, measure, px
		)
		if (
			text_size.y > tallest_size.y
			or (is_equal_approx(text_size.y, tallest_size.y) and text_size.x > tallest_size.x)
		):
			best_key = notice_key
			tallest_size = text_size
	return best_key


## Count of Sets before Set `set_index` of `year` whose notices come from `stretch`.
static func _sets_before(stretch: int, year: int, set_index: int) -> int:
	var count: int = 0
	for set_number: int in (year - 1) * SetConfig.SETS_PER_YEAR + set_index:
		@warning_ignore("integer_division")
		var year_of: int = set_number / SetConfig.SETS_PER_YEAR + 1
		var set_stretch: int = stretch_of(year_of, set_number % SetConfig.SETS_PER_YEAR)
		count += 1 if set_stretch == stretch else 0
	return count


## Shuffles a stretch's pool for one pass, using a stream seeded from the run seed, stretch
## and pass.
static func _order(run_seed: int, stretch: int, cycle: int) -> Array[int]:
	var stream: RandomNumberGenerator = RandomNumberGenerator.new()
	stream.seed = hash([run_seed, stretch, cycle])
	var order: Array[int] = []
	for index: int in NOTICES:
		order.append(index)
	for index: int in range(NOTICES - 1, 0, -1):
		var swap_index: int = stream.randi_range(0, index)
		var swapped: int = order[index]
		order[index] = order[swap_index]
		order[swap_index] = swapped
	return order
