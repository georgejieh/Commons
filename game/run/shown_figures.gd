class_name ShownFigures
extends RefCounted
## Decides how screens show the run's figures. A dark figure (a meter or the norm) shows as
## "None reported" for the rest of the run, with no pulse, sound or board dread; the true
## value keeps counting. Past the last art stage every figure reads as a success, and only
## the ledger shows the true values.

## String key for a dark figure, or any meter past the last art stage.
const NONE_REPORTED: String = "figure.none_reported"
## String key for coupons past the last art stage.
const AMPLE: String = "figure.coupons.ample"
## String key for the Quota past the last art stage.
const FULFILLED: String = "figure.quota.fulfilled"
## String key for the ledger's Quota line with progress and target.
const QUOTA: String = "table.quota"
## String key for the ledger's Quota line under a dark norm, with progress only.
const QUOTA_DARK: String = "table.quota.dark"


## True past the last art stage, where every figure reads as a success.
static func all_success() -> bool:
	return ArtStages.past_last()


## True when screens show `figure` as it truly is. Only then may a change to it be
## signalled with a pulse, sound, band or board dread.
static func is_true(state: RunView, figure: String) -> bool:
	return not all_success() and not is_dark(state, figure)


## True when `figure` has gone dark in this run, at any stage.
static func is_dark(state: RunView, figure: String) -> bool:
	return state.is_dark(figure)


## The meter value the board's dread uses: `value` while shown truly, else 0.
static func board(state: RunView, figure: String, value: int) -> int:
	return value if is_true(state, figure) else 0


## A meter's or the norm's value as text: the number, or "None reported".
static func meter(state: RunView, figure: String, value: int) -> String:
	return str(value) if is_true(state, figure) else none_reported()


## Coupons as text using the count string `key`, or "ample" past the last art stage.
## Coupons never go dark.
static func coupons(amount: int, key: String) -> String:
	if all_success():
		return TranslationServer.translate(AMPLE)
	return Strings.count(key, amount)


## True when the Quota's target is shown.
static func shows_target(state: RunView) -> bool:
	return is_true(state, RunCorrections.NORM)


## Quota text for the bar: progress and target; progress alone under a dark norm; or
## "fulfilled" past the last art stage.
static func quota(state: RunView, progress: float, target: float) -> String:
	if all_success():
		return TranslationServer.translate(FULFILLED)
	if not shows_target(state):
		return TranslationServer.translate(QUOTA_DARK).format({"progress": Strings.score(progress)})
	return TranslationServer.translate(QUOTA).format(
		{"progress": Strings.score(progress), "target": Strings.score(target)}
	)


## True when the Quota shows as met: it is met, or the stage is past the last.
static func reads_met(met: bool) -> bool:
	return met or all_success()


## Replacement text for a figure on a stat tile, or "" when its number shows as it is.
static func tile_text(state: RunView, figure: String) -> String:
	if is_true(state, figure):
		return ""
	match figure:
		RunCorrections.COUPONS:
			return TranslationServer.translate(AMPLE)
		RunCorrections.PROGRESS:
			return TranslationServer.translate(FULFILLED)
	return none_reported()


## A meter's value on the ledger: the number, or "None reported" if dark.
static func ledger_meter(state: RunView, figure: String, value: int) -> String:
	return none_reported() if is_dark(state, figure) else str(value)


## Quota text for the ledger: progress and target, or progress alone under a dark norm.
static func ledger_quota(state: RunView, progress: float, target: float) -> String:
	if is_dark(state, RunCorrections.NORM):
		return TranslationServer.translate(QUOTA_DARK).format({"progress": Strings.score(progress)})
	return TranslationServer.translate(QUOTA).format(
		{"progress": Strings.score(progress), "target": Strings.score(target)}
	)


## The text for a dark meter or norm: "None reported".
static func none_reported() -> String:
	return TranslationServer.translate(NONE_REPORTED)
