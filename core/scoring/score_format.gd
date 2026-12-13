class_name ScoreFormat
extends RefCounted
## Short-scale display: 1,250 becomes 1.3K. Suffixes come from the string table under
## SUFFIX_KEYS, so the caller passes them in. Past the last suffix it uses an exponent.

## String keys of the thousand, million, billion and trillion suffixes, in order.
const SUFFIX_KEYS: PackedStringArray = [
	"score.suffix.thousand",
	"score.suffix.million",
	"score.suffix.billion",
	"score.suffix.trillion",
]
## Factor between one suffix and the next.
const SCALE: float = 1000.0
## Rounding step of a shortened number: one decimal.
const SHOWN_DECIMALS: float = 0.1
## Rounding step of a Rate or Zeal: the hundredth, so 0.75 Zeal is not shown as 0.8.
const FACTOR_STEP: float = 0.01


## Returns `value` with the suffix for its scale, keeping the number below 1000.
static func short(value: float, suffixes: PackedStringArray) -> String:
	var clamped: float = Scorer.clamp_score(value)
	var sign_text: String = "-" if clamped < 0.0 else ""
	var scaled: float = absf(clamped)
	if scaled < SCALE:
		return sign_text + str(int(scaled))
	var step: int = 0
	while scaled >= SCALE and step < suffixes.size():
		scaled /= SCALE
		step += 1
	if snappedf(scaled, SHOWN_DECIMALS) >= SCALE and step < suffixes.size():
		scaled /= SCALE
		step += 1
	var shown: float = snappedf(scaled, SHOWN_DECIMALS)
	if shown >= SCALE:
		return sign_text + String.num_scientific(snappedf(absf(clamped), 1.0))
	return "%s%.1f%s" % [sign_text, shown, suffixes[step - 1]]


## Returns a multiplier such as Rate or Zeal: whole numbers without decimals, others to two
## decimals, and large ones in short-scale form.
static func factor(value: float, suffixes: PackedStringArray) -> String:
	var shown: float = snappedf(value, FACTOR_STEP)
	if absf(shown) >= SCALE or is_equal_approx(shown, roundf(shown)):
		return short(roundf(shown), suffixes)
	return String.num(shown, 2)
