class_name RunBooks
extends RefCounted
## The run's books: which figures went dark, how far corrections raised the norm and shop
## prices (as percents that compound), and the number of corrections.

## Divisor that converts a whole-number percent to a fraction.
const PERCENT: int = 100
## Rates and caps for the file and corrections, used when a caller gives none.
const DEFAULT_PARAMS: BooksParams = preload("res://data/run/books.tres")
## The figures that can go dark: a lowered meter, or a lowered norm.
const DARKENS: Array[String] = [
	RunCorrections.FAMINE,
	RunCorrections.DENUNCIATION,
	RunCorrections.RESENTMENT,
	RunCorrections.NORM,
]

## Figures shown as "None reported", in the order they went dark. The true value keeps
## counting out of sight.
var dark: Array[String] = []
## Percent corrections have raised every later Quota's target.
var norm_percent: int = 0
## The part of `norm_percent` in force for the current Quota, set by start_quota.
var norm_in_force: int = 0
## Percent corrections have raised both shops' prices.
var price_percent: int = 0
## Corrections this run that changed or darkened a figure.
var corrections: int = 0


## Rebuilds the books from the save; a missing field takes its empty value.
static func from_dict(data: Dictionary) -> RunBooks:
	var books: RunBooks = RunBooks.new()
	books.dark.assign(data.get("dark", []))
	books.norm_percent = int(data.get("norm_percent", 0))
	books.norm_in_force = int(data.get("norm_in_force", 0))
	books.price_percent = int(data.get("price_percent", 0))
	books.corrections = int(data.get("corrections", 0))
	return books


## The books as a map for the run save; from_dict reads it back.
func to_dict() -> Dictionary:
	return {
		"dark": dark.duplicate(),
		"norm_percent": norm_percent,
		"norm_in_force": norm_in_force,
		"price_percent": price_percent,
		"corrections": corrections,
	}


## True when `figure` is shown as None reported.
func is_dark(figure: String) -> bool:
	return dark.has(figure)


## True when `value` is a valid books record: each dark figure can go dark and appears
## once, every number is a whole count, and the norm in force is at most the norm.
static func is_valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var data: Dictionary = value
	if not data.get("dark") is Array:
		return false
	var seen: Array[String] = []
	for figure: Variant in data["dark"]:
		if not figure is String or not DARKENS.has(figure) or seen.has(figure):
			return false
		seen.append(figure)
	for key: String in ["norm_percent", "norm_in_force", "price_percent", "corrections"]:
		var number: Variant = data.get(key)
		if not RunState.is_count(number):
			return false
	return data["norm_in_force"] <= data["norm_percent"]


## Starts a Quota: the norm raise so far takes force for it.
static func start_quota(state: RunState) -> void:
	state.books.norm_in_force = state.books.norm_percent


## Percent the family's file raises every target of a run that began with `entries` in it:
## `entry_percent` each, up to `entry_cap_percent`.
static func file_percent(entries: int, params: BooksParams = DEFAULT_PARAMS) -> int:
	return mini(maxi(entries, 0) * params.entry_percent, params.entry_cap_percent)


## The target raised by the file and the corrections in force; unchanged when neither
## applies.
static func raised_target(
	target_value: float, state: RunState, params: BooksParams = DEFAULT_PARAMS
) -> float:
	var filed: int = file_percent(state.identity.file_entries, params)
	var corrected: int = state.books.norm_in_force
	if filed == 0 and corrected == 0:
		return target_value
	return target_value * (PERCENT + filed) / PERCENT * (PERCENT + corrected) / PERCENT


## A shop price including the corrections' raise, rounded up.
static func priced(state: RunState, price: int) -> int:
	var raise: int = state.books.price_percent
	if raise == 0:
		return price
	@warning_ignore("integer_division")
	return (price * (PERCENT + raise) + PERCENT - 1) / PERCENT


## Compounds a percent raise by `ratio`, rounded up and capped: the raise that a raise of
## `percent` becomes when the figure it follows grew `ratio` times.
static func compound(percent: int, ratio: float, cap: int) -> int:
	if not ratio > 1.0:
		return percent
	var raised: float = (PERCENT + percent) * ratio - PERCENT
	return clampi(ceili(minf(raised, float(cap))), percent, maxi(cap, percent))
