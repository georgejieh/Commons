class_name PerfRow
extends RefCounted
## One row of the budget report: the budget, the measurement, the verdict and the sample
## count. A row that was not measured says why and is never a pass.

enum Verdict { PASS, MISS, INFO, NOT_MEASURED }

const NAMES: Array[String] = ["PASS", "MISS", "INFO", "NOT MEASURED"]

var name: String
var budget: String
var measured: String
var verdict: Verdict
var samples: String
var note: String


func _init(
	row_name: String,
	row_budget: String,
	row_measured: String,
	row_verdict: Verdict,
	row_samples: String = "",
	row_note: String = ""
) -> void:
	name = row_name
	budget = row_budget
	measured = row_measured
	verdict = row_verdict
	samples = row_samples
	note = row_note


## Returns a row for which nothing was measured, with `reason` as its note.
static func unmeasured(row_name: String, row_budget: String, reason: String) -> PerfRow:
	return PerfRow.new(row_name, row_budget, "not measured", Verdict.NOT_MEASURED, "", reason)


## Returns a row that is PASS if `within_budget`, else MISS.
static func judged(
	row_name: String,
	row_budget: String,
	row_measured: String,
	within_budget: bool,
	row_samples: String,
	row_note: String = ""
) -> PerfRow:
	var verdict_of: Verdict = Verdict.PASS if within_budget else Verdict.MISS
	return PerfRow.new(row_name, row_budget, row_measured, verdict_of, row_samples, row_note)


## Returns the verdict as the report writes it.
func verdict_text() -> String:
	return NAMES[verdict]


## Returns the row as one line of the tool's console output.
func line() -> String:
	return (
		"%s | budget %s | measured %s | %s | samples %s"
		% [name, budget, measured, verdict_text(), samples if not samples.is_empty() else "-"]
	)


## Returns the row as a line of the report's table.
func table_line() -> String:
	var measured_text: String = measured if note.is_empty() else "%s (%s)" % [measured, note]
	return (
		"| %s | %s | %s | %s | %s |"
		% [name, budget, measured_text.replace("|", "/"), verdict_text(), samples]
	)
