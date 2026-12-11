extends GdUnitTestSuite
## The brigade notice on the table's wall at every text size (ADR 0034): its paper grows
## upward from where it hangs at Standard, its bottom and left edges and its width kept,
## so its words stay on it and clear of the status line under it and the Campaign tray
## above; the redaction bars each lie over one of the first lines of its text. ClipCheck
## does not see this: nothing clips, the notice only grew into the status line's room.

const SEED: int = 4301
const SCREEN: Vector2i = Vector2i(1920, 1080)

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	get_tree().root.size = SCREEN
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _table_at(level: int) -> TableScreen:
	Settings.set_value(TextSize.SETTING, level)
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return table


func test_the_notice_grows_upward_and_keeps_clear_at_every_size() -> void:
	for level: int in TextSize.count():
		var table: TableScreen = await _table_at(level)
		var dressing: DreadDressing = table.dressing
		dressing.post_notice(dressing.tallest_notice())
		await await_idle_frame()
		await await_idle_frame()
		var notice: Rect2 = dressing.notice_rect()
		var at: String = "size %d: %s" % [level, notice]
		assert_float(notice.end.y).override_failure_message(at).is_equal(
			DreadDressing.notice_at().end.y
		)
		assert_float(notice.position.x).override_failure_message(at).is_equal(
			DreadDressing.notice_at().position.x
		)
		assert_float(notice.size.x).override_failure_message(at).is_equal(
			DreadDressing.notice_at().size.x
		)
		if level == 0:
			assert_bool(notice.is_equal_approx(DreadDressing.notice_at())).is_true()
		var words: Rect2 = dressing.notice_words().get_global_rect()
		assert_bool(notice.encloses(words)).override_failure_message(at).is_true()
		var status: Label = table.you
		(
			assert_bool(notice.intersects(status.get_global_rect()))
			. override_failure_message(at)
			. is_false()
		)
		var campaigns: TableCampaigns = table.campaigns
		var tray: CampaignTray = campaigns.tray
		if tray.is_visible_in_tree() and tray.get_global_rect().has_area():
			(
				assert_bool(notice.intersects(tray.get_global_rect()))
				. override_failure_message(at)
				. is_false()
			)


func test_each_redaction_bar_lies_over_a_line_of_the_notice() -> void:
	for level: int in TextSize.count():
		for shown: bool in [false, true]:
			var table: TableScreen = await _table_at(level)
			var dressing: DreadDressing = table.dressing
			# The dread layers drive the bars' weight each update; the bars' place is the
			# same either way.
			dressing.show_piece("redaction", 1.0 if shown else 0.0)
			await await_idle_frame()
			var words: Label = dressing.notice_words()
			var top: float = words.get_global_rect().position.y
			var line_tall: float = words.get_line_height()
			var pitch: float = line_tall + words.get_theme_constant("line_spacing")
			var bars: Array[Rect2] = dressing.redaction_rects()
			assert_int(bars.size()).is_equal(DreadDressing.REDACTION_LINES)
			assert_int(words.get_line_count()).is_greater_equal(bars.size())
			for line: int in bars.size():
				var band: Rect2 = Rect2(
					words.get_global_rect().position.x, top + line * pitch, 1.0, line_tall
				)
				var bar: Rect2 = bars[line]
				var at: String = "size %d line %d: %s over %s" % [level, line, bar, band]
				var inside: bool = (
					bar.position.y >= band.position.y - 0.5 and bar.end.y <= band.end.y + 0.5
				)
				assert_bool(inside).override_failure_message(at).is_true()
				(
					assert_bool(dressing.notice_rect().encloses(bar))
					. override_failure_message(at)
					. is_true()
				)


## Every deal of a run, in order, as year, Set and round.
func _deals() -> Array[Vector3i]:
	var deals: Array[Vector3i] = []
	var rounds: int = SetConfig.DEFAULT_PARAMS.max_rounds
	for year: int in range(1, SetConfig.DEFAULT_PARAMS.years + 1):
		for set_index: int in SetConfig.SETS_PER_YEAR:
			for round_index: int in rounds:
				deals.append(Vector3i(year, set_index, round_index))
	return deals


## The notices a run started from run_seed posts, deal by deal.
func _sequence(run_seed: int) -> Array[String]:
	var keys: Array[String] = []
	for deal: Vector3i in _deals():
		keys.append(BrigadeNotices.key(run_seed, deal.x, deal.y, deal.z))
	return keys


## A Year's stretch is its own for its first two Quotas; its boss Quota posts from the
## next stretch along, and the last stretch is the last.
func test_the_stretch_follows_the_year_and_steps_on_at_the_boss() -> void:
	var expected: Dictionary[Vector2i, int] = {
		Vector2i(1, 0): 0,
		Vector2i(1, 1): 0,
		Vector2i(1, 2): 1,
		Vector2i(2, 1): 0,
		Vector2i(2, 2): 1,
		Vector2i(3, 0): 1,
		Vector2i(3, 2): 2,
		Vector2i(5, 1): 1,
		Vector2i(5, 2): 2,
		Vector2i(6, 0): 2,
		Vector2i(6, 2): 2,
		Vector2i(8, 2): 2,
	}
	for at: Vector2i in expected:
		var stretch: int = BrigadeNotices.stretch_of(at.x, at.y)
		assert_int(stretch).override_failure_message(str(at)).is_equal(expected[at])
		var key: String = BrigadeNotices.key(SEED, at.x, at.y, 0)
		var middle: String = ".%s." % BrigadeNotices.STRETCHES[expected[at]]
		assert_str(key).override_failure_message(key).contains(middle)


## Within a stretch each pass through its pool posts every notice once, two deals in a row
## never post the same one, and every key is a real string.
func test_no_notice_comes_again_until_its_pool_is_used_up() -> void:
	for run_seed: int in [SEED, 7, 90210]:
		var by_stretch: Dictionary[int, Array] = {}
		var last: String = ""
		for deal: Vector3i in _deals():
			var key: String = BrigadeNotices.key(run_seed, deal.x, deal.y, deal.z)
			assert_str(key).override_failure_message(key).is_not_equal(last)
			last = key
			var stretch: int = BrigadeNotices.stretch_of(deal.x, deal.y)
			if not by_stretch.has(stretch):
				by_stretch[stretch] = []
			var posted: Array = by_stretch[stretch]
			posted.append(key)
		for stretch: int in by_stretch:
			var keys: Array = by_stretch[stretch]
			for start: int in range(0, keys.size(), BrigadeNotices.NOTICES):
				var one_pass: Array = keys.slice(start, start + BrigadeNotices.NOTICES)
				var seen: Dictionary[String, bool] = {}
				for key: String in one_pass:
					seen[key] = true
				var at: String = "seed %d stretch %d pass from %d" % [run_seed, stretch, start]
				assert_int(seen.size()).override_failure_message(at).is_equal(one_pass.size())
	for key: String in BrigadeNotices.keys():
		assert_str(tr(key)).override_failure_message(key).is_not_equal(key)
	assert_int(BrigadeNotices.keys().size()).is_greater_equal(30)


## Two runs post their notices in different orders; the same run posts the same order.
func test_each_run_has_its_own_order() -> void:
	assert_array(_sequence(SEED)).is_equal(_sequence(SEED))
	assert_array(_sequence(SEED)).is_not_equal(_sequence(SEED + 1))


## A table opened on a resumed run posts the notice it posted before the save.
func test_a_resumed_table_posts_the_same_notice() -> void:
	var table: TableScreen = await _table_at(0)
	var posted: String = table.dressing.notice_text()
	assert_str(posted).is_equal(tr(BrigadeNotices.key(SEED, 1, 0, 0)))
	assert_bool(_app.continue_run()).is_true()
	table = await _table_at(0)
	assert_str(table.dressing.notice_text()).is_equal(posted)


## No notice of any pool stands taller than the first at any text size, so nothing laid
## out round the notice moves when it changes.
func test_no_notice_stands_taller_than_the_first() -> void:
	for level: int in TextSize.count():
		var table: TableScreen = await _table_at(level)
		var dressing: DreadDressing = table.dressing
		dressing.post_notice(BrigadeNotices.FIRST_NOTICE)
		await await_idle_frame()
		await await_idle_frame()
		var first: float = dressing.notice_rect().size.y
		for key: String in BrigadeNotices.keys():
			dressing.post_notice(key)
			await await_idle_frame()
			await await_idle_frame()
			assert_str(dressing.notice_text()).is_equal(tr(key))
			var where: String = "%s at size %d" % [key, level]
			var tall: float = dressing.notice_rect().size.y
			assert_float(tall).override_failure_message(where).is_less_equal(first + 0.5)


## The score tally keeps clear of the notice on its left and of the action column on its
## right for an ordinary play; a sum of very wide numbers may lie over the notice, which
## is dressing, and still never over the column.
func test_the_tally_keeps_clear_of_the_notice_and_the_buttons() -> void:
	Settings.set_value("reduced_motion", true)
	var table: TableScreen = await _table_at(0)
	var dressing: DreadDressing = table.dressing
	var moments: TableMoments = table.moments
	for wide: bool in [false, true]:
		var scored: RunEvent = RunEvent.new(
			RunEvent.Type.PLAY_SCORED, 0, 0, 999999.0 if wide else 567.0
		)
		scored.grain = 9999.0 if wide else 54.0
		scored.rate = 96.0 if wide else 7.0
		scored.zeal = 12.5 if wide else 1.5
		moments.sequence.play(scored, 0.0)
		await await_idle_frame()
		await await_idle_frame()
		var tally: Rect2 = moments.tally.get_global_rect()
		assert_bool(tally.has_area()).is_true()
		assert_bool(tally.intersects(table.actions.get_global_rect())).is_false()
		if not wide:
			assert_bool(tally.intersects(dressing.notice_rect())).is_false()
	Settings.set_value("reduced_motion", false)
