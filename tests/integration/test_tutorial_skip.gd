extends GdUnitTestSuite
## The tutorial's Skip matches Menu: the same plate, size and text size, centred on the rack's
## line. At the table it stands rack_gap before Menu's keys (RackLine.arrival_skip) with the
## row ending one of its own gaps before it; on a page with no rack it sits in the top right
## corner (RackLine.page_corner). Checked at every text size and window size. It overlaps
## nothing on the rack, and in both shops it stays clear of the head row's rails and everything
## hanging from them.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## Longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 20000
## Largest allowed deviation of a measured edge, in pixels.
const SLACK: float = 1.0
## Reforms with the longest names, which fill the rail enough to make it fold.
const HELD: Array[String] = [
	"supply_cooperative", "enlarged_committee", "work_point_reform", "unplanned_economy"
]

static var _save_path: String = TestFolder.of("test_tutorial_skip") + "run.json"

var _app: App = null
## Menu's plate rectangle on screen, measured at the table.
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
			var context: String = "text %d at %s" % [level, screen]
			_app = AppKit.make(self)
			await await_idle_frame()
			_app.arrival.start()
			await _until_prompt()
			await _check_at_the_table(context)
			_app.show_screen(ScreenId.STORE, true)
			for _frame: int in 3:
				await await_idle_frame()
			_check_in_the_corner(context + " in the store")
			_check_the_rails_clear(context + " in the store")
			_app.controller.run_loop().state.reforms.assign(HELD)
			for shop: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				_app.show_screen(shop, true)
				for _frame: int in 3:
					await await_idle_frame()
				_check_in_the_corner("%s in %s holding Reforms" % [context, shop])
				_check_the_rails_clear("%s in %s holding Reforms" % [context, shop])
			_app.arrival.skip()
			_app.free()
			_app = null
			Saves.profile_service().delete()
			Saves.run_service().delete()


func _check_at_the_table(context: String) -> void:
	var table: TableScreen = _app.switcher.current() as TableScreen
	assert_object(table).override_failure_message(context).is_not_null()
	for _frame: int in 3:
		await await_idle_frame()
	var skip: PropButton = _app.arrival.layer.skip_button() as PropButton
	assert_object(skip).override_failure_message(context).is_not_null()
	var menu: PropButton = table.hud.menu
	var skip_rect: Rect2 = skip.get_global_transform() * skip.plate_rect()
	_menu_plate = menu.get_global_transform() * menu.plate_rect()
	var message: String = "%s: Skip %s, Menu %s" % [context, skip_rect, _menu_plate]
	assert_vector(skip_rect.size).override_failure_message(message).is_equal_approx(
		_menu_plate.size, Vector2.ONE * SLACK
	)
	assert_float(skip_rect.get_center().y).override_failure_message(message).is_equal_approx(
		RackLine.rail_line(), SLACK
	)
	assert_vector(skip.get_global_rect().size).override_failure_message(message).is_equal_approx(
		skip_rect.size, Vector2.ONE * SLACK
	)
	# Skip holds its place rack_gap before the keys whatever the rack holds, and the row ends
	# one of its own gaps before Skip.
	var keys: Rect2 = ArtSilhouette.in_rect(menu.rest_face(), menu.thing_rect())
	var gap: float = menu.global_position.x + keys.position.x - skip_rect.end.x
	var row: RackRow = table.hud.rack()
	var row_end: float = -INF
	for child: Node in row.get_children():
		if (child as Control).visible:
			row_end = maxf(row_end, ArtSilhouette.on_screen(child as Control).end.x)
	var ahead: float = skip_rect.position.x - row_end
	message += ", gaps %.1f before and %.1f after, the row's %.1f" % [ahead, gap, row.gap]
	prints("SKIP AT THE TABLE", message)
	var rack_gap: float = TableDesk.DESK.rack_gap
	assert_float(gap).override_failure_message(message).is_equal_approx(rack_gap, SLACK)
	assert_float(ahead).override_failure_message(message).is_between(row.gap - SLACK, row.gap + 2.0)
	var kept: Rect2 = RackLine.arrival_skip(skip_rect.size, menu.get_theme_font("font"))
	(
		assert_vector(skip.get_global_rect().position)
		. override_failure_message(message)
		. is_equal_approx(kept.position, Vector2.ONE * SLACK)
	)
	assert_int(skip.get_theme_font_size("font_size")).is_equal(
		menu.get_theme_font_size("font_size")
	)
	assert_object(skip.rest_face()).is_null()
	var hud: TableHud = table.hud
	for child: Node in hud.rack().get_children():
		var other: Rect2 = (child as Control).get_global_rect()
		assert_bool(other.intersects(skip_rect)).override_failure_message(message).is_false()


## Skip sits in the page corner; Menu sits elsewhere on the shelf, further left.
func _check_in_the_corner(context: String) -> void:
	var skip: PropButton = _app.arrival.layer.skip_button() as PropButton
	var skip_rect: Rect2 = skip.get_global_transform() * skip.plate_rect()
	var corner: Rect2 = RackLine.page_corner(_menu_plate.size)
	var message: String = "%s: Skip %s, the corner %s" % [context, skip_rect, corner]
	assert_vector(skip_rect.position).override_failure_message(message).is_equal_approx(
		corner.position, Vector2.ONE * SLACK
	)
	assert_vector(skip_rect.size).override_failure_message(message).is_equal_approx(
		_menu_plate.size, Vector2.ONE * SLACK
	)


## The head row's painted rails, and the plate, notices and name cards on them, keep
## skip_clear from Skip, and every name card lies inside the rail's area.
func _check_the_rails_clear(context: String) -> void:
	var store: StoreScreen = _app.switcher.current() as StoreScreen
	var skip: PropButton = _app.arrival.layer.skip_button() as PropButton
	var skip_rect: Rect2 = skip.get_global_transform() * skip.plate_rect()
	var rail_rects: Array[Rect2] = StoreTutorial.rails(store)
	assert_bool(rail_rects.is_empty()).override_failure_message(context).is_false()
	var strip: ReformStrip = store.reform_stall.strip
	var rows: Array[Control] = [strip]
	if store.market:
		rows.append(strip.get_parent().get_child(0) as Control)
	for row: Control in rows:
		for hung: Node in row.get_children():
			if (hung as Control).is_visible_in_tree():
				rail_rects.append((hung as Control).get_global_rect())
	for index: int in strip.held_count():
		var tag: Rect2 = strip.tag(index).get_global_rect()
		var message: String = "%s: name card %s, rail %s" % [context, tag, strip.get_global_rect()]
		(
			assert_bool(strip.get_global_rect().grow(SLACK).encloses(tag))
			. override_failure_message(message)
			. is_true()
		)
	for rail_rect: Rect2 in rail_rects:
		var message: String = "%s: Skip %s, %s" % [context, skip_rect, rail_rect]
		assert_bool(rail_rect.intersects(skip_rect)).override_failure_message(message).is_false()
		var across: float = maxf(
			skip_rect.position.x - rail_rect.end.x, rail_rect.position.x - skip_rect.end.x
		)
		var down: float = maxf(
			skip_rect.position.y - rail_rect.end.y, rail_rect.position.y - skip_rect.end.y
		)
		assert_float(maxf(across, down)).override_failure_message(message).is_greater_equal(
			RoomKit.ROOM.skip_clear - SLACK
		)


## Skips table events and tutorial follow-ups until a prompt shows.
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
