extends GdUnitTestSuite
## Menu layout at every text size at 1920x1080 and 1280x800: settings sheets fit the page,
## Controls rows end on a whole row, dialogs cover the notice wall's board, Set summary
## seals stay on the paper and apart, and dialog text keeps clear of its rule.

const SEED: int = 5303
## How far a dialog sheet may leave the board uncovered at an edge (the board's frame), in pixels.
const BOARD_SLACK: float = 30.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(screen_id: String) -> Control:
	var shown: Control = _app.show_screen(screen_id, true)
	await await_idle_frame()
	await await_idle_frame()
	return shown


## Returns every [text size level, window size] pair.
func _each() -> Array[Array]:
	var pairs: Array[Array] = []
	for level: int in TextSize.count():
		for screen_size: Vector2i in ClipCheck.SIZES:
			pairs.append([level, screen_size])
	return pairs


func _at(pair: Array) -> String:
	Settings.set_value(TextSize.SETTING, int(pair[0]))
	get_tree().root.size = pair[1]
	return "text size %d at %s" % [pair[0], pair[1]]


func test_the_settings_sheets_stand_whole_at_every_size() -> void:
	for pair: Array in _each():
		var context: String = _at(pair)
		var screen: SettingsScreen = await _show(ScreenId.SETTINGS)
		var view: Rect2 = screen.scroll().get_global_rect().grow(ClipCheck.SLACK)
		for sheet: Control in screen.sheets():
			var rect: Rect2 = sheet.get_global_rect()
			(
				assert_bool(view.encloses(rect))
				. override_failure_message("%s %s" % [context, rect])
				. is_true()
			)
		var fade: ScrollFade = screen.scroll().find_child("ScrollFade", false, false)
		assert_object(fade).override_failure_message(context).is_not_null()
		assert_bool(fade.more_below()).override_failure_message(context).is_false()
		var problems: PackedStringArray = []
		ClipCheck.check(screen, context, problems)
		assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## At the table, the note about when a new size takes effect sits below the size boxes,
## aligned with them, and above the toggles.
func test_the_tables_text_size_line_stands_under_its_boxes() -> void:
	_app.new_run(SEED)
	for pair: Array in _each():
		var context: String = _at(pair)
		var table: TableScreen = await _show(ScreenId.TABLE)
		table.hud.menu.pressed.emit()
		var pause: PauseMenu = table.pause
		TestInput.press(self, pause.main, tr("pause.settings"))
		await await_idle_frame()
		var note: Label = _labelled(pause, tr("settings.text_size.table"))
		var standard: Control = pause.find_child(SettingsPanel.TEXT_SIZE_BOX % 0, true, false)
		var largest: Control = pause.find_child(SettingsPanel.TEXT_SIZE_BOX % 2, true, false)
		var motion: Control = _labelled_button(pause, tr("settings.reduced_motion"))
		var line: Rect2 = note.get_global_rect()
		assert_float(line.position.x).override_failure_message(context).is_greater_equal(
			standard.get_global_rect().position.x - ClipCheck.SLACK
		)
		assert_float(line.position.y).override_failure_message(context).is_greater_equal(
			largest.get_global_rect().end.y - ClipCheck.SLACK
		)
		assert_float(line.end.y).override_failure_message(context).is_less_equal(
			motion.get_global_rect().position.y + ClipCheck.SLACK
		)
		pause.visible = false


## Every key ticket is either whole inside the scroll or wholly past its cut, and the fade
## covers the cut while more rows lie below.
func test_the_controls_rows_stop_at_a_whole_row() -> void:
	for pair: Array in _each():
		var context: String = _at(pair)
		var screen: ControlsScreen = await _show(ScreenId.CONTROLS)
		var page: ControlsPage = screen.page()
		var rows: ProseScroll = page.rows_scroll()
		var view: Rect2 = rows.get_global_rect().grow(ClipCheck.SLACK)
		for action: String in KeyBindings.ACTIONS:
			var rect: Rect2 = page.ticket(action).get_global_rect()
			var whole: bool = view.encloses(rect) or rect.position.y >= view.end.y - ClipCheck.SLACK
			(
				assert_bool(whole)
				. override_failure_message("%s %s %s" % [context, action, rect])
				. is_true()
			)
		var fade: ScrollFade = rows.find_child("ScrollFade", false, false)
		assert_bool(fade.more_below()).is_equal(rows.can_scroll())
		# The scroll bar is beside the keys, not at the far side of the page.
		assert_float(page.size.x).override_failure_message(context).is_less(1000.0)


## The verdict and record dialogs cover the notice wall's blank board.
func test_the_notice_wall_dialogs_cover_the_board() -> void:
	_app.new_run(SEED)
	for pair: Array in _each():
		var context: String = _at(pair)
		for screen_id: String in [ScreenId.SET_SUMMARY, ScreenId.DOSSIER, ScreenId.ROUND_SUMMARY]:
			var screen: Control = await _show(screen_id)
			var art: TextureRect = screen.get_child(0) as TextureRect
			var board: Rect2 = _on_cover(art, SheetPad.BOARD)
			board = board.intersection(get_tree().root.get_visible_rect()).grow(-BOARD_SLACK)
			var sheet: Control = _sheet_of(screen)
			var failure: String = "%s %s: %s over %s" % [context, screen_id, _drawn(sheet), board]
			assert_bool(_drawn(sheet).encloses(board)).override_failure_message(failure).is_true()
			_check_padding(sheet, "%s %s" % [context, screen_id])


## The overfulfilled seal does not overlap the met seal, and both are on the paper.
func test_the_set_summarys_seals_stay_on_the_paper() -> void:
	_app.new_run(SEED)
	for pair: Array in _each():
		var context: String = _at(pair)
		var screen: SetSummaryScreen = await _show(ScreenId.SET_SUMMARY)
		var met_seal: InkSeal = screen.bar().seal
		var overfulfilled_seal: InkSeal = screen.over_seal()
		var paper: Rect2 = _drawn(_sheet_of(screen)).grow(-SheetPad.RULE)
		var over_rect: Rect2 = overfulfilled_seal.get_global_rect().grow(
			overfulfilled_seal.size.x * 0.05
		)
		var met_rect: Rect2 = met_seal.get_global_rect().grow(met_seal.size.x * 0.05)
		assert_bool(over_rect.intersects(met_rect)).override_failure_message(context).is_false()
		for rect: Rect2 in [over_rect, met_rect]:
			(
				assert_bool(paper.encloses(rect))
				. override_failure_message("%s %s in %s" % [context, rect, paper])
				. is_true()
			)


## The pause menu, its confirmation question and the year summary keep text clear of the
## rule, and the question has its own title.
func test_the_dialogs_keep_their_padding() -> void:
	_app.new_run(SEED)
	for pair: Array in _each():
		var context: String = _at(pair)
		var table: TableScreen = await _show(ScreenId.TABLE)
		table.hud.menu.pressed.emit()
		var pause: PauseMenu = table.pause
		await await_idle_frame()
		_check_padding(_sheet_of(pause.main), context + " menu")
		TestInput.press(self, pause.main, tr("menu.abandon"))
		await await_idle_frame()
		var confirm: Control = _sheet_of(pause.confirm)
		_check_padding(confirm, context + " question")
		assert_object(_labelled(confirm, tr("menu.abandon"))).is_not_null()
		pause.visible = false
		var year: Control = await _show(ScreenId.YEAR_SUMMARY)
		_check_padding(_sheet_of(year), context + " year")


## Checks that no label or button on `sheet` is closer to its edge than the padding.
func _check_padding(sheet: Control, context: String) -> void:
	var inside: Rect2 = sheet.get_global_rect().grow(-SheetPad.INSET + ClipCheck.SLACK)
	for node: Node in sheet.find_children("*", "Control", true, false):
		var control: Control = node as Control
		var has_words: bool = control is Label or control is Button
		if not has_words or not control.is_visible_in_tree() or control.get_parent() is InkSeal:
			continue
		var rect: Rect2 = control.get_global_rect()
		(
			assert_bool(inside.encloses(rect))
			. override_failure_message(
				"%s: %s at %s, inside %s" % [context, control.get_path(), rect, inside]
			)
			. is_true()
		)


## Returns the first panel under `root` that uses the dialog padding.
func _sheet_of(root: Node) -> PanelContainer:
	for node: Node in root.find_children("*", "PanelContainer", true, false):
		var panel: PanelContainer = node as PanelContainer
		var style: StyleBox = panel.get_theme_stylebox("panel")
		if style != null and style.content_margin_left == SheetPad.INSET:
			return panel
	return null


## Returns the screen rectangle of `share`, a rect in fractions of a picture that `art`
## scales to cover its area.
func _on_cover(art: TextureRect, share: Rect2) -> Rect2:
	var picture: Vector2 = art.texture.get_size()
	var shown: Rect2 = art.get_global_rect()
	var scale: float = maxf(shown.size.x / picture.x, shown.size.y / picture.y)
	var corner: Vector2 = shown.position + (shown.size - picture * scale) / 2.0
	return Rect2(corner + share.position * picture * scale, share.size * picture * scale)


func _drawn(control: Control) -> Rect2:
	var shown: Transform2D = control.get_global_transform()
	return Rect2(shown.origin, control.size * shown.get_scale())


func _labelled(root: Node, text: String) -> Label:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text == text and (node as Label).is_visible_in_tree():
			return node as Label
	return null


func _labelled_button(root: Node, text: String) -> Button:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node as Button
	return null


## The collection's scroll is as wide as its cards so its bar sits beside them, and it
## fades at the cut while more lies below.
func test_the_collections_bar_stands_beside_its_cards() -> void:
	for pair: Array in _each():
		var context: String = _at(pair)
		var screen: CollectionScreen = await _show(ScreenId.COLLECTION)
		var scroll: ScrollContainer = screen.scroll()
		var right: float = 0.0
		for entry: Control in screen.entries():
			right = maxf(right, entry.get_global_rect().end.x)
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		var gap: float = bar.get_global_rect().position.x - right
		assert_float(gap).override_failure_message("%s gap %.0f" % [context, gap]).is_between(
			0.0, CollectionScreen.BAR_ROOM + ClipCheck.SLACK
		)
		var fade: ScrollFade = scroll.find_child("ScrollFade", false, false)
		assert_bool(fade.more_below()).override_failure_message(context).is_true()
