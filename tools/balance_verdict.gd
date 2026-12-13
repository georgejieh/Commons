class_name BalanceVerdict
extends RefCounted
## Judges the target "mixed > private > collective > 0" on survival of the eighth Year. Each
## gap holds only if the lower end of one strategy's 90% interval is above the upper end of
## the next, and collective's lower end is above 0.

## Two-sided 90% normal quantile.
const Z_90: float = 1.6448536269514722
## Strategies from the one that should survive most to the one that should survive least.
const ORDER: Array[String] = ["mixed", "private", "collective"]
## Seeds per strategy needed before the result counts as a nightly reading.
const NIGHTLY_SEEDS: int = 300

var passed: bool = false
## Each gap that fails: "mixed > private", "private > collective" or "collective > 0".
var failed_gaps: Array[String] = []
## Strategies in `ORDER` with no runs; if any, the ordering is not judged.
var missing: Array[String] = []


## Returns the 90% Wilson score interval for `survived` out of `runs`, as (lower, upper).
static func wilson(survived: int, runs: int) -> Vector2:
	if runs <= 0:
		return Vector2(0.0, 1.0)
	var share: float = float(survived) / runs
	var z: float = Z_90
	var z2: float = z * z
	var denominator: float = 1.0 + z2 / runs
	var centre: float = (share + z2 / (2.0 * runs)) / denominator
	var half: float = (
		z * sqrt(share * (1.0 - share) / runs + z2 / (4.0 * runs * runs)) / denominator
	)
	var lower: float = 0.0 if survived == 0 else maxf(centre - half, 0.0)
	var upper: float = 1.0 if survived == runs else minf(centre + half, 1.0)
	return Vector2(lower, upper)


## Returns the verdict for `survivals`, keyed by strategy name, each as survived runs (x)
## out of runs played (y).
static func judge(survivals: Dictionary[String, Vector2i]) -> BalanceVerdict:
	var verdict: BalanceVerdict = BalanceVerdict.new()
	for strategy: String in ORDER:
		if not survivals.has(strategy) or survivals[strategy].y <= 0:
			verdict.missing.append(strategy)
	if not verdict.missing.is_empty():
		return verdict
	for index: int in ORDER.size() - 1:
		var upper: Vector2i = survivals[ORDER[index]]
		var lower: Vector2i = survivals[ORDER[index + 1]]
		if wilson(upper.x, upper.y).x <= wilson(lower.x, lower.y).y:
			verdict.failed_gaps.append("%s > %s" % [ORDER[index], ORDER[index + 1]])
	var last: Vector2i = survivals[ORDER[-1]]
	if wilson(last.x, last.y).x <= 0.0:
		verdict.failed_gaps.append("%s > 0" % ORDER[-1])
	verdict.passed = verdict.failed_gaps.is_empty()
	return verdict


## Returns one line saying PASS or FAIL and which gaps fail.
func line() -> String:
	if not missing.is_empty():
		return "FAIL: not judged, no runs for %s" % ", ".join(missing)
	if passed:
		return "PASS: mixed > private > collective > 0, every gap past the 90% intervals"
	return "FAIL: %s does not hold past the 90%% intervals" % ", ".join(failed_gaps)
