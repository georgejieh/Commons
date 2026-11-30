extends GdUnitTestSuite
## The Arrival page before the arrival (ADR 0026): its words and buttons keep clear of the
## sheet's printed border, the line stands evenly between the border's sides, and the two
## buttons stand together in the sheet's middle, at every text size and both window shapes.
## The heading and the line are set on the middle too, nothing empty stands over the
## heading, and the foot is deeper than the head, so the block does not sit low.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## The least clear between anything on the sheet and the paper's edge, in pixels: the
## printed rule is about 18 px in, and the words keep 24 px inside it.
const CLEAR: float = 40.0
## How far two gaps that should match may differ, in pixels.
const EVEN: float = 2.0

static var _save_path: String = TestFolder.of("test_arrival_page") + "run.json"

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


func test_the_page_keeps_clear_of_its_border_and_stands_even() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var app: App = AppKit.make(self)
			await await_idle_frame()
			await TestInput.tap_key(self, KEY_ENTER)
			for _frame: int in 3:
				await await_idle_frame()
			var page: ArrivalScreen = app.switcher.current() as ArrivalScreen
			assert_object(page).is_not_null()
			_check(page, "text %d at %s" % [level, screen])
			app.free()


func _check(page: ArrivalScreen, where: String) -> void:
	# Found by what they are, so this reads on a page built either way.
	var panel: Control = page.find_children("*", "PanelContainer", true, false)[0]
	var paper: Rect2 = panel.get_global_rect()
	var line: Rect2 = Rect2()
	for node: Node in page.find_children("*", "Label", true, false):
		if (node as Label).text == page.text():
			line = (node as Label).get_global_rect()
	var row: Rect2 = page.sit_in_button().get_global_rect().merge(
		page.skip_button().get_global_rect()
	)
	for piece: Rect2 in [line, row]:
		var said: String = "%s: %s in %s" % [where, piece, paper]
		assert_bool(paper.grow(-CLEAR).encloses(piece)).override_failure_message(said).is_true()
	var left: float = line.position.x - paper.position.x
	var right: float = paper.end.x - line.end.x
	assert_float(left).override_failure_message("%s line" % where).is_equal_approx(right, EVEN)
	assert_float(row.get_center().x).override_failure_message("%s buttons" % where).is_equal_approx(
		paper.get_center().x, EVEN
	)
	# The owner's build had an empty line over the heading and the words set left, so the
	# block sat low and left of buttons that stood in the middle.
	for label: Label in [page.title_label(), page.line_label()]:
		var set_on: int = label.horizontal_alignment
		assert_int(set_on).override_failure_message(where).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	var head: float = page.title_label().get_global_rect().position.y - paper.position.y
	var foot: float = paper.end.y - row.end.y
	assert_float(head).override_failure_message("%s head" % where).is_equal_approx(
		float(ArrivalScreen.PADDING), EVEN
	)
	assert_float(foot - head).override_failure_message("%s foot" % where).is_equal_approx(
		float(ArrivalScreen.FOOT), EVEN
	)
