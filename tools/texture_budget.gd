extends SceneTree
## Measures texture memory of a full table scene: a seeded run with every Cadre slot filled and
## every card face shown, at corruption stages 0, 4 and 9, reading the texture-memory monitor
## each time. This also catches art from an earlier stage that stays loaded. Reports the peak
## and exits 1 when over budget. Needs a real renderer, not --headless. Run:
##   godot --path . --script res://tools/texture_budget.gd -- [--budget-mb 128]

const SEED: int = 4242
const SETTLE_FRAMES: int = 30
const MB: float = 1024.0 * 1024.0
const STAGES: Array[int] = [0, 4, 9]
const USAGE: String = "texture_budget.gd -- [--budget-mb MB] [--profile NAME]"
const DEFAULT_BUDGET_MB: float = 128.0

var _budget_mb: float = DEFAULT_BUDGET_MB
var _options: ToolOptions


func _initialize() -> void:
	_options = ToolOptions.new(USAGE)
	_budget_mb = _options.number("budget-mb", DEFAULT_BUDGET_MB, 1.0)
	if _options.failed():
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	WalkProfile.keep_run(root, "texture_budget", _options)
	# Loaded at run time: the scene uses autoloads, which a --script tool cannot see when compiling.
	var scene: PackedScene = load("res://ui/main.tscn")
	var app: Node = scene.instantiate()
	root.add_child(app)
	app.call("new_run", SEED)
	var peak: float = 0.0
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var table: Node = app.call("show_screen", ScreenId.TABLE, true)
		_show_all_cadres(WalkBase.member(table, "board"))
		_show_all_cards(table)
		for _frame: int in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		var used: float = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / MB
		print("stage %d texture memory: %.1f MB" % [stage, used])
		peak = maxf(peak, used)
	var verdict: String = "PASS" if peak <= _budget_mb else "OVER"
	print("texture memory: %.1f MB peak of %.0f MB budget, %s" % [peak, _budget_mb, verdict])
	quit(0 if peak <= _budget_mb else 1)


## Fills every slot of the notice board with Cadre art, one picture per slot.
func _show_all_cadres(board: Node) -> void:
	var store_pool: CadrePool = load("res://data/run/cadre_pool.tres")
	var market_pool: CadrePool = load("res://data/run/market_pool.tres")
	var cadres: Array[ModifierDef] = store_pool.cadres + market_pool.cadres
	var pictures: Array[TextureRect] = []
	pictures.assign(WalkBase.member(board, "pictures"))
	var kit: GDScript = load("res://ui/screens/screen_kit.gd")
	for index: int in mini(pictures.size(), cadres.size()):
		pictures[index].texture = kit.call("cadre_art", cadres[index].id)


## Binds every card of the deck to a view acquired from the table's pool.
func _show_all_cards(table: Node) -> void:
	# Reached by name: a card view references the screens' kit, which needs the autoloads.
	var pool: Object = WalkBase.member(table, "pool")
	for deck_id: int in Deck.SIZE:
		var view: Control = pool.call("acquire")
		if view == null:
			return
		view.call("bind", Deck.new().card(deck_id))
