extends SceneTree
## Measures every row of the performance budget and writes a report. Exits 1 if a measured row
## misses, 2 on bad options; an unmeasured row is never a pass. Usage:
##   godot --headless --path . --script res://tools/perf_budget.gd -- --out reports/perf_budget.md
## Without --headless and with --windowed-rows it also measures startup, frame time, nodes and
## memory. Options: --seed N, --hands N, --movegen-hands N, --bot-deals N, --expert-deals N
## (0 skips Expert), --save-sets N, --save-reps N, --frame-seconds S, --profile NAME, --out PATH.

const USAGE: String = (
	"perf_budget.gd -- [--seed N] [--hands N] [--movegen-hands N] [--bot-deals N]"
	+ " [--expert-deals N] [--save-sets N] [--save-reps N] [--frame-seconds S]"
	+ " [--windowed-rows] [--profile NAME] [--out PATH]"
)

var _rows: Array[PerfRow] = []
var _options: ToolOptions


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_options = ToolOptions.new(USAGE)
	var first_seed: int = _options.integer("seed", PerfLimits.DEFAULT_SEED)
	var hands: int = _options.integer("hands", PerfLimits.DEFAULT_HANDS, 1)
	var movegen_hands: int = _options.integer("movegen-hands", PerfLimits.DEFAULT_MOVEGEN_HANDS, 1)
	var bot_deals: int = _options.integer("bot-deals", PerfLimits.DEFAULT_BOT_DEALS, 1)
	var expert_deals: int = _options.integer("expert-deals", PerfLimits.DEFAULT_EXPERT_DEALS, 0)
	var sets: int = _options.integer("save-sets", PerfLimits.DEFAULT_SAVE_SETS, 1)
	var reps: int = _options.integer("save-reps", PerfLimits.DEFAULT_SAVE_REPS, 1)
	var frame_seconds: float = _options.number(
		"frame-seconds", PerfLimits.DEFAULT_FRAME_SECONDS, 1.0
	)
	var out_path: String = _options.path("out", PerfLimits.DEFAULT_OUT)
	if _options.failed():
		quit(2)
		return
	var core: PerfCore = PerfCore.new(first_seed)
	_add(core.classification(hands))
	_add(core.move_generation(movegen_hands))
	for row: PerfRow in core.bots(bot_deals):
		_add(row)
	if expert_deals > 0:
		_add(core.expert(expert_deals))
	else:
		_add(
			PerfRow.unmeasured(
				"Bot decision, Expert", PerfLimits.expert_budget(), "--expert-deals 0"
			)
		)
	var folder: String = WalkProfile.folder(PerfLimits.SAVE_BASE, _options)
	for row: PerfRow in PerfSaves.new(first_seed, sets, reps, folder).rows():
		_add(row)
	await _windowed(first_seed, frame_seconds)
	_finish(out_path, first_seed, reps)


func _windowed(first_seed: int, frame_seconds: float) -> void:
	var rows: Array[PerfRow]
	if not _options.has("windowed-rows"):
		rows = PerfWindow.unmeasured("run without --headless and with --windowed-rows")
	elif not PerfWindow.has_window():
		rows = PerfWindow.unmeasured(PerfWindow.NO_WINDOW)
	else:
		rows = await PerfWindow.new(self, first_seed, frame_seconds, _options).measure()
	for row: PerfRow in rows:
		_add(row)


func _add(row: PerfRow) -> void:
	_rows.append(row)
	print(row.line())


func _finish(out_path: String, first_seed: int, reps: int) -> void:
	var row_kind: String = (
		"windowed rows asked for" if _options.has("windowed-rows") else "headless rows"
	)
	var run_line: String = "seed %d, %d save repetitions, %s" % [first_seed, reps, row_kind]
	var text: String = PerfReport.markdown(_rows, PerfReport.machine_facts(), run_line)
	var saved: bool = ToolFiles.write(out_path, text) == OK
	print(PerfReport.summary(_rows))
	print("Report at %s" % out_path)
	quit(0 if PerfReport.missed(_rows) == 0 and saved else 1)
