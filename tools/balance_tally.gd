class_name BalanceTally
extends RefCounted
## Collects the harness's run results by strategy and writes them as CSV, one row per run,
## ordered by seed and then by strategy in the order requested.

var strategies: Array[String] = []
var _runs: Array[BalanceResult] = []


func _init(names: Array[String] = BalanceDriver.STRATEGIES) -> void:
	strategies = names.duplicate()


## Adds one run's `result`.
func add(result: BalanceResult) -> void:
	_runs.append(result)


## Returns every run, failed ones too, ordered by seed and then strategy.
func runs() -> Array[BalanceResult]:
	var ordered: Array[BalanceResult] = _runs.duplicate()
	ordered.sort_custom(
		func(a: BalanceResult, b: BalanceResult) -> bool:
			if a.seed_value != b.seed_value:
				return a.seed_value < b.seed_value
			return strategies.find(a.strategy) < strategies.find(b.strategy)
	)
	return ordered


## Returns the runs of `strategy` that played to their end.
func played(strategy: String) -> Array[BalanceResult]:
	return runs().filter(
		func(run: BalanceResult) -> bool: return run.strategy == strategy and not run.failed()
	)


## Returns the failed runs, in seed and strategy order.
func failures() -> Array[BalanceResult]:
	return runs().filter(func(run: BalanceResult) -> bool: return run.failed())


## Returns, per strategy, the survived runs (x) and the runs played to their end (y).
func survivals() -> Dictionary[String, Vector2i]:
	var by_strategy: Dictionary[String, Vector2i] = {}
	for strategy: String in strategies:
		var counted: Array[BalanceResult] = played(strategy)
		var survived: int = (
			counted.filter(func(run: BalanceResult) -> bool: return run.survived).size()
		)
		by_strategy[strategy] = Vector2i(survived, counted.size())
	return by_strategy


## Returns whether the strategies' survival rates are in the required order.
func verdict() -> BalanceVerdict:
	return BalanceVerdict.judge(survivals())


## Returns the share of `strategy`'s runs that ended with `outcome`.
func outcome_share(strategy: String, outcome: String) -> float:
	var counted: Array[BalanceResult] = played(strategy)
	if counted.is_empty():
		return 0.0
	var matched: int = (
		counted.filter(func(run: BalanceResult) -> bool: return run.outcome == outcome).size()
	)
	return float(matched) / counted.size()


## Returns the mean of a result field over `strategy`'s runs, or only those with `outcome`.
func mean(strategy: String, field: String, outcome: String = "") -> float:
	var counted: Array[BalanceResult] = played(strategy)
	if not outcome.is_empty():
		counted = counted.filter(func(run: BalanceResult) -> bool: return run.outcome == outcome)
	if counted.is_empty():
		return 0.0
	var total: float = 0.0
	for run: BalanceResult in counted:
		total += float(run.get(field))
	return total / counted.size()


## Returns Quotas met as a share of Quotas played, over `strategy`'s runs.
func quotas_met_share(strategy: String) -> float:
	var met: int = 0
	var played_quotas: int = 0
	for run: BalanceResult in played(strategy):
		met += run.quotas_met
		played_quotas += run.quotas_played
	return float(met) / played_quotas if played_quotas > 0 else 0.0


## Returns `strategy`'s rows for the Quota at `index`, over its runs played to their end.
func quota_rows(strategy: String, index: int) -> Array[BalanceQuota]:
	var rows: Array[BalanceQuota] = []
	for run: BalanceResult in played(strategy):
		for row: BalanceQuota in run.ledger.quotas:
			if row.index == index:
				rows.append(row)
	return rows


## Returns every Quota of every completed run as CSV, ordered by seed and then strategy.
func quotas_csv() -> String:
	var lines: PackedStringArray = PackedStringArray([BalanceQuota.HEADER])
	for run: BalanceResult in runs():
		if not run.failed():
			lines.append_array(run.ledger.csv(run.seed_value, run.strategy))
	return "\n".join(lines) + "\n"


## Returns every run as a row of reports/balance_runs.csv. Without `with_seconds` the run
## time is left out, so two runs of the same seeds compare byte for byte.
func csv(with_seconds: bool = true) -> String:
	var lines: PackedStringArray = PackedStringArray([BalanceResult.HEADER])
	for run: BalanceResult in runs():
		lines.append(run.csv(with_seconds))
	return "\n".join(lines) + "\n"
