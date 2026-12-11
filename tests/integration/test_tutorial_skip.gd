extends GdUnitTestSuite
## The arrival's Skip is Menu's twin (ADR 0026, ADR 0046): the same riveted plate, its
## size and its size of words, its middle on the rack's line; at the table in the rack's
## row before Menu's keys, with the row's own gaps either side, and on a page with no rack
## in the top right corner over the controls' labels (RackLine.page_corner), at every text
## size and at both window shapes. It overlaps nothing on the rack, and in both shops the
## head row's rails, with all that hangs from them, end clear of it.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## The longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 20000
## How far a measured edge may stray, in pixels.
const SLACK: float = 1.0
## Reforms with the longest names, so the rail is full enough to fold.
const HELD: Array[String] = [
	"supply_cooperative", "enlarged_committee", "work_point_reform", "unplanned_economy"
]

static var _save_path: String = TestFolder.of("test_tutorial_skip") + "run.json"

var _app: App = null
## Menu's plate on screen, as measured at the table.
var _menu_plate: Rect2 = Rect2()
var _was_size: Vector2i
var _saved: Dictionary[String, Variant] = {}


func before_test() -> void:
	_was_size = get_tree().root.size
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
	Settings.set_value("content_note_seen", true)
	Settings.set_value("reduced_motion", true)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func after_test() -> void:
	get_tree().root.size = _was_size
	Settings.set_value(TextSize.SETTING, 0)
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_skip_keeps_the_menus_corner() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var where: String = "text %d at %s" % [level, screen]
			_app = AppKit.make(self)
			await await_idle_frame()
			_app.arrival.start()
			await _until_prompt()
			await _check_at_the_table(where)
			_app.show_screen(ScreenId.STORE, true)
			for _frame: int in 3:
				await await_idle_frame()
			_check_in_the_corner(where + " in the store")
			_check_the_rails_clear(where + " in the store")
			_app.controller.run_loop().state.reforms.assign(HELD)
			for shop: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				_app.show_screen(shop, true)
				for _frame: int in 3:
					await await_idle_frame()
				_check_in_the_corner("%s in %s holding Reforms" % [where, shop])
				_check_the_rails_clear("%s in %s holding Reforms" % [where, shop])
			_app.arrival.skip()
			_app.free()
			_app = null
			Saves.profile_service().delete()
			Saves.run_service().delete()


func _check_at_the_table(where: String) -> void:
	var table: TableScreen = _app.switcher.current() as TableScreen
	assert_object(table).override_failure_message(where).is_not_null()
	for _frame: int in 3:
		await await_idle_frame()
	var skip: PropButton = _app.arrival.layer.skip_button() as PropButton
	assert_object(skip).override_failure_message(where).is_not_null()
	var menu: PropButton = table.hud.menu
	var at: Rect2 = skip.get_global_transform() * skip.plate_rect()
	_menu_plate = menu.get_global_transform() * menu.plate_rect()
	var said: String = "%s: Skip %s, Menu %s" % [where, at, _menu_plate]
	assert_vector(at.size).override_failure_message(said).is_equal_approx(
		_menu_plate.size, Vector2.ONE * SLACK
	)
	assert_float(at.get_center().y).override_failure_message(said).is_equal_approx(
		RackLine.rail_line(), SLACK
	)
	assert_vector(skip.get_global_rect().size).override_failure_message(said).is_equal_approx(
		at.size, Vector2.ONE * SLACK
	)
	# Since fix 22 the row shares the room it has between its gaps, so the gap before the
	# keys is the row's own gap, not rack_gap; the one before Skip is the same.
	var keys: Rect2 = ArtSilhouette.in_rect(menu.rest_face(), menu.thing_rect())
	var gap: float = menu.global_position.x + keys.position.x - at.end.x
	var row: RackRow = table.hud.rack()
	var row_end: float = -INF
	for thing: Node in row.get_children():
		if (thing as Control).visible:
			row_end = maxf(row_end, ArtSilhouette.on_screen(thing as Control).end.x)
	var ahead: float = at.position.x - row_end
	said += ", gaps %.1f before and %.1f after, the row's %.1f" % [ahead, gap, row.gap]
	prints("SKIP AT THE TABLE", said)
	assert_float(gap).override_failure_message(said).is_between(row.gap - SLACK, row.gap + 2.0)
	assert_float(ahead).override_failure_message(said).is_between(row.gap - SLACK, row.gap + 2.0)
	assert_int(skip.get_theme_font_size("font_size")).is_equal(
		menu.get_theme_font_size("font_size")
	)
	assert_object(skip.rest_face()).is_null()
	var hud: TableHud = table.hud
	for thing: Node in hud.rack().get_children():
		var other: Rect2 = (thing as Control).get_global_rect()
		assert_bool(other.intersects(at)).override_failure_message(said).is_false()


## Until fix 22 this corner was Menu's own place at the table; Menu now stands on the
## shelf, further left, and Skip keeps the corner it always held on the pages.
func _check_in_the_corner(where: String) -> void:
	var skip: PropButton = _app.arrival.layer.skip_button() as PropButton
	var at: Rect2 = skip.get_global_transform() * skip.plate_rect()
	var corner: Rect2 = RackLine.page_corner(_menu_plate.size)
	var said: String = "%s: Skip %s, the corner %s" % [where, at, corner]
	assert_vector(at.position).override_failure_message(said).is_equal_approx(
		corner.position, Vector2.ONE * SLACK
	)
	assert_vector(at.size).override_failure_message(said).is_equal_approx(
		_menu_plate.size, Vector2.ONE * SLACK
	)


## The head row's painted rails, and the plate, notices and name cards on them, keep
## skip_clear from Skip; every name card still lies inside the rail's place.
func _check_the_rails_clear(where: String) -> void:
	var store: StoreScreen = _app.switcher.current() as StoreScreen
	var skip: PropButton = _app.arrival.layer.skip_button() as PropButton
	var at: Rect2 = skip.get_global_transform() * skip.plate_rect()
	var things: Array[Rect2] = StoreTutorial.rails(store)
	assert_bool(things.is_empty()).override_failure_message(where).is_false()
	var strip: ReformStrip = store.reform_stall.strip
	var rows: Array[Control] = [strip]
	if store.market:
		rows.append(strip.get_parent().get_child(0) as Control)
	for row: Control in rows:
		for hung: Node in row.get_children():
			if (hung as Control).is_visible_in_tree():
				things.append((hung as Control).get_global_rect())
	for index: int in strip.held_count():
		var tag: Rect2 = strip.tag(index).get_global_rect()
		var said: String = "%s: name card %s, rail %s" % [where, tag, strip.get_global_rect()]
		(
			assert_bool(strip.get_global_rect().grow(SLACK).encloses(tag))
			. override_failure_message(said)
			. is_true()
		)
	for thing: Rect2 in things:
		var said: String = "%s: Skip %s, %s" % [where, at, thing]
		assert_bool(thing.intersects(at)).override_failure_message(said).is_false()
		var across: float = maxf(at.position.x - thing.end.x, thing.position.x - at.end.x)
		var down: float = maxf(at.position.y - thing.end.y, thing.position.y - at.end.y)
		assert_float(maxf(across, down)).override_failure_message(said).is_greater_equal(
			RoomKit.ROOM.skip_clear - SLACK
		)


## Hurries the table and the follow-ups until a prompt shows.
func _until_prompt() -> void:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		var director: TutorialDirector = _app.arrival.director
		if director == null or director.phase() == TutorialDirector.Phase.PROMPT:
			break
		if director.is_held():
			director.release()
		var table: TableScreen = _app.switcher.current() as TableScreen
		if table != null:
			table.skip_events()
		await await_idle_frame()
