class_name RunCorrections
extends RefCounted
## The books command: figures reported from outside the game are accepted as official.
## Out-of-range figures are clamped; only a malformed command is refused. Higher coupons
## or progress raise later Quota targets (and, for coupons, shop prices). A meter reported
## higher is raised; reported lower, the true value stays and the figure goes dark. The
## norm behaves likewise.

## Figure name for coupons.
const COUPONS: String = "coupons"
## Figure name for progress toward the Quota's target.
const PROGRESS: String = "progress"
## Figure name for the Famine meter.
const FAMINE: String = "famine"
## Figure name for the Denunciation meter.
const DENUNCIATION: String = "denunciation"
## Figure name for Resentment.
const RESENTMENT: String = "resentment"
## Figure name for the norm (the overfulfilment steps, RunState.norm_steps).
const NORM: String = "norm"
## Every figure the books can correct, in the order corrections apply them.
const FIGURES: Array[String] = [COUPONS, PROGRESS, FAMINE, DENUNCIATION, RESENTMENT, NORM]
## Resentment cause logged for a reported rise.
const CAUSE: String = "books"


## True when `value` holds valid figures: known figures only, each a number, with progress
## also allowed as a float saved as hex bits (RunState.float_text).
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var figures: Dictionary = value
	for figure: Variant in figures:
		if not figure is String or not FIGURES.has(figure):
			return false
		var reported: Variant = figures[figure]
		if figure == PROGRESS and reported is String:
			var text: String = reported
			if text.length() != 16 or not text.is_valid_hex_number():
				return false
		elif not (reported is int or reported is float):
			return false
	return true


## Returns the figures in saved form: each clamped to its field's range, whole figures
## as integers and progress as hex bits. Call only on valid figures.
static func clamped(
	figures: Dictionary, params: RunParams, resentment: ResentmentParams, books: BooksParams
) -> Dictionary:
	var kept: Dictionary = {}
	for figure: String in FIGURES:
		if not figures.has(figure):
			continue
		if figure == PROGRESS:
			var progress: float = _progress(figures[figure])
			kept[figure] = RunState.float_text(clampf(progress, 0.0, Scorer.MAX_SCORE))
			continue
		var upper_bound: int = books.norm_steps_max
		match figure:
			COUPONS:
				upper_bound = books.coupons_max
			FAMINE, DENUNCIATION:
				upper_bound = params.meter_max
			RESENTMENT:
				upper_bound = resentment.cap
		kept[figure] = _whole(figures[figure], upper_bound)
	return kept


## Applies clamped figures against the true values in `state`, logging meter and
## Resentment changes into `events`, and returns what was corrected. `target` is the
## Quota's target in force; a reported progress gain is measured against it.
static func apply(
	state: RunState,
	figures: Dictionary,
	target: float,
	meters: MeterTable,
	params: RunParams,
	resentment: ResentmentParams,
	books: BooksParams,
	events: Array[RunEvent],
	player: int
) -> BooksCorrection:
	var correction: BooksCorrection = BooksCorrection.new()
	var norm_before: int = state.books.norm_percent
	var price_before: int = state.books.price_percent
	if figures.has(COUPONS):
		_coupons(state, int(figures[COUPONS]), books, correction)
	if figures.has(PROGRESS):
		var reported: float = RunState.float_from_text(str(figures[PROGRESS]))
		_progress_figure(state, reported, target, books, correction)
	for meter: String in [FAMINE, DENUNCIATION]:
		if figures.has(meter):
			var amount: int = int(figures[meter])
			var true_value: int = RunMeters.value(state, meter)
			if _note(state, meter, true_value, amount, correction) > 0:
				RunMeters.report(state, meter, amount, meters, params, player, events)
	if figures.has(RESENTMENT):
		var amount: int = int(figures[RESENTMENT])
		var true_value: int = state.resentment
		if _note(state, RESENTMENT, true_value, amount, correction) > 0:
			Resentment.add(state, amount - true_value, CAUSE, resentment, events)
	if figures.has(NORM):
		var steps: int = int(figures[NORM])
		if _note(state, NORM, state.norm_steps, steps, correction) > 0:
			state.norm_steps = steps
	correction.norm_added = state.books.norm_percent - norm_before
	correction.price_added = state.books.price_percent - price_before
	if not correction.is_empty():
		state.books.corrections += 1
	return correction


## Sets coupons to the reported figure. If higher, the norm and both shops' prices rise by
## reported over true, treating a true count of 0 as 1.
static func _coupons(
	state: RunState, reported: int, books: BooksParams, correction: BooksCorrection
) -> void:
	var true_value: int = state.coupons
	if reported == true_value:
		return
	correction.add(COUPONS, true_value, reported)
	if reported > true_value:
		var ratio: float = float(reported) / maxi(true_value, 1)
		_raise_norm(state, ratio, books)
		var prices: int = state.books.price_percent
		state.books.price_percent = RunBooks.compound(prices, ratio, books.price_cap_percent)
	state.coupons = reported


## Sets progress to the reported figure. If higher, the norm rises by the gain as a share
## of the Quota's target.
static func _progress_figure(
	state: RunState, reported: float, target: float, books: BooksParams, correction: BooksCorrection
) -> void:
	var true_value: float = state.set_progress
	if RunState.float_text(reported) == RunState.float_text(true_value):
		return
	correction.add(PROGRESS, true_value, reported)
	if reported > true_value and target > 0.0:
		_raise_norm(state, 1.0 + (reported - true_value) / target, books)
	state.set_progress = reported


static func _raise_norm(state: RunState, ratio: float, books: BooksParams) -> void:
	var norm: int = state.books.norm_percent
	state.books.norm_percent = RunBooks.compound(norm, ratio, books.norm_cap_percent)


## Records a correction. A lower report darkens the figure and changes nothing else.
## Returns 1 for a higher report, -1 for lower and 0 for equal.
static func _note(
	state: RunState, figure: String, true_value: int, reported: int, correction: BooksCorrection
) -> int:
	if reported == true_value:
		return 0
	correction.add(figure, true_value, reported)
	if reported > true_value:
		return 1
	if not state.books.is_dark(figure):
		state.books.dark.append(figure)
		correction.dark.append(figure)
	return -1


static func _progress(value: Variant) -> float:
	var progress: float = RunState.float_from_text(value) if value is String else float(value)
	return 0.0 if is_nan(progress) else progress


## `value` as a whole number clamped to 0..`upper_bound`; NaN becomes 0.
static func _whole(value: Variant, upper_bound: int) -> int:
	var number: float = float(value)
	if is_nan(number):
		return 0
	return int(clampf(floorf(number), 0.0, float(upper_bound)))
