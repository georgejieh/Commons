extends GdUnitTestSuite
## The desk the first-launch pages share, at every text size in both windows, in its fullest
## state: twelve wide letters on the line with the stamp's mark, a refusal written under it and
## its family's entry marked, the content note open with all its lines, and Wang's slip with his
## line. The register's gutter, the tray and the slip stand on the desk's centre line and the
## note where the Rules spread lies; each seal stands in its compartment with its name inside
## it; words sit on their rules and cross no gutter, page edge, border or other thing; labels
## lie under their things; no two things overlap or come near a glass corner clip; and every
## control is at least MOST_SMALL pixels across.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## The widest name the line takes: twelve of its widest letters.
const WIDEST: String = "Wmwmwmwmwmwm"
## Least size of a control's smaller side, in pixels.
const MOST_SMALL: float = 56.0
## Least gap kept from a glass corner clip, in pixels.
const CLIP_CLEAR: float = 8.0
## Most a word's baseline may sit from its place just above its rule, in pixels.
const ON_RULE: float = 1.5

static var _save_path: String = TestFolder.of("test_register_desk") + "run.json"

var _was_size: Vector2i
var _saved: Dictionary[String, Variant] = {}
var _layout: RegisterLayout = ArrivalDesk.LAYOUT


func before_test() -> void:
	_was_size = get_tree().root.size
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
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


## The register's art is shown nowhere else, so it is not kept loaded once the desk is gone.
func test_the_registers_art_is_freed_with_the_last_desk() -> void:
	var desk: ArrivalDesk = ArrivalDesk.new()
	add_child(desk)
	await await_idle_frame()
	var register_file: String = RoomKit.art(RoomParts.REGISTER).resource_path
	assert_bool(ResourceLoader.has_cached(register_file)).is_true()
	desk.free()
	await await_idle_frame()
	assert_bool(ResourceLoader.has_cached(register_file)).is_false()


func test_the_register_page_holds_its_fullest_state() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var app: App = await _launch(level, screen, true)
			var page: SurnameScreen = app.switcher.current() as SurnameScreen
			var book: RegisterBook = page.desk().book
			page.field().text = WIDEST
			book.note.text = tr(Surnames.REFUSED_KEY).format({"name": WIDEST})
			book.refused = RunDefaults.VILLAGE.families.size() - 1
			book.sealed = true
			await await_idle_frame()
			var where: String = "register, text %d at %s" % [level, screen]
			_check_desk(page.desk(), where)
			_check_book(book, where)
			_check_seals(page.desk().tray, where)
			app.free()


func test_the_content_note_lies_open_over_the_desk() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var app: App = await _launch(level, screen, false)
			var page: ContentNoteScreen = app.switcher.current() as ContentNoteScreen
			var where: String = "note, text %d at %s" % [level, screen]
			_check_notice(page.notice(), where)
			_check_seals(page.desk().tray, where)
			var focus: Control = get_viewport().gui_get_focus_owner()
			assert_object(focus).override_failure_message(where).is_same(page.notice().go_on)
			for seal: NameSeal in page.desk().tray.seals:
				assert_int(seal.focus_mode).is_equal(Control.FOCUS_NONE)
			app.free()


func test_wangs_slip_lies_where_the_tray_stood() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var app: App = await _launch(level, screen, true)
			await TestInput.tap_key(self, KEY_ENTER)
			await await_idle_frame()
			var page: ArrivalScreen = app.switcher.current() as ArrivalScreen
			var where: String = "arrival, text %d at %s" % [level, screen]
			var slip: TutorialSlip = page.slip()
			var paper: Rect2 = slip.get_global_rect()
			var words: Rect2 = Rect2(
				paper.position + slip.words_rect().position, slip.words_rect().size
			)
			assert_bool(paper.encloses(words)).override_failure_message(where).is_true()
			_on_centre(paper.get_center().x, where + " slip")
			var things: Array[Rect2] = [
				_painted(page.desk().book), page.skip_button().get_global_rect()
			]
			for thing: Rect2 in things:
				assert_bool(paper.intersects(thing)).override_failure_message(where).is_false()
			_check_clips(page.desk(), [paper], where)
			app.free()


func _launch(level: int, screen: Vector2i, note_seen: bool) -> App:
	Settings.set_value(TextSize.SETTING, level)
	Settings.set_value("content_note_seen", note_seen)
	get_tree().root.size = screen
	var app: App = AppKit.make(self)
	for _frame: int in 3:
		await await_idle_frame()
	return app


## The book's gutter and the tray on the centre line, the gaps under them, the props on their
## spots with their labels under them, and nothing overlapping or near a clip.
func _check_desk(desk: ArrivalDesk, where: String) -> void:
	var book: Rect2 = _painted(desk.book)
	var tray: Rect2 = desk.tray.painted()
	tray.position += desk.tray.global_position
	_on_centre(desk.book.global_position.x + desk.book.gutter(), where + " gutter")
	_on_centre(tray.get_center().x, where + " tray")
	var glass: Rect2 = TableDesk.DESK.glass
	var between: float = tray.position.y - book.end.y
	var edges: Array[float] = [book.position.y - glass.position.y, glass.end.y - tray.end.y]
	var spacing: String = "%s between %.1f, to the glass's edges %s" % [where, between, edges]
	assert_float(between).override_failure_message(spacing).is_greater_equal(_layout.tray_gap - 0.5)
	for edge: float in edges:
		assert_float(edge).override_failure_message(spacing).is_greater_equal(_layout.glass_clear)
	var poster: Rect2 = desk.poster.surface.get_global_rect()
	(
		assert_bool(poster.encloses(glass))
		. override_failure_message("%s poster %s leaves the glass %s bare" % [where, poster, glass])
		. is_true()
	)
	var column: float = _thing(desk.stamp).get_center().x
	var kept_off: float = glass.end.x + _layout.wood_clear + desk.stamp.size.x / 2.0
	(
		assert_float(column)
		. override_failure_message("%s stamp at %.1f" % [where, column])
		. is_equal_approx(maxf(TableDesk.stamp_column(), kept_off), ClipCheck.SLACK)
	)
	var taken: Array[Rect2] = [book, tray]
	for prop: PropButton in desk.props():
		var thing: Rect2 = _thing(prop)
		var plate: Rect2 = prop.plate_rect()
		plate.position += prop.global_position
		var message: String = "%s %s thing %s plate %s" % [where, prop.text, thing, plate]
		assert_float(plate.position.y).override_failure_message(message).is_greater_equal(
			thing.end.y - ClipCheck.SLACK
		)
		assert_float(absf(plate.get_center().x - thing.get_center().x)).is_less_equal(1.0)
		var size: Vector2 = prop.get_global_rect().size
		assert_float(minf(size.x, size.y)).override_failure_message(message).is_greater_equal(
			MOST_SMALL
		)
		taken.append_array([thing, plate])
	_check_apart(taken, where)
	var cup: Rect2 = desk.cup.get_global_rect()
	var clear: String = "%s cup %s book %s" % [where, cup, book]
	(
		assert_bool(cup.position.x >= TableDesk.left_line() and cup.end.x <= book.position.x)
		. override_failure_message(clear)
		. is_true()
	)
	for prop: PropButton in [desk.stamp, desk.slip]:
		var on_wood: bool = prop.get_global_rect().position.x >= glass.end.x + _layout.wood_clear
		assert_bool(on_wood).override_failure_message("%s %s" % [where, prop.text]).is_true()
	var weight: Rect2 = desk.weight().get_global_rect()
	assert_bool(_thing(desk.slip).intersects(weight)).override_failure_message(where).is_true()
	_check_clips(desk, taken, where)


## Every word on its rule, inside its page and clear of the gutter, the marks and the pencil.
func _check_book(book: RegisterBook, where: String) -> void:
	var origin: Vector2 = book.global_position
	var pencil: Rect2 = _pencil(book.get_parent() as ArrivalDesk)
	var pages: Array[Rect2] = book.pages()
	for index: int in book.entries.size():
		var entry: Label = book.entries[index]
		var rule: float = book.rule_y(index % _layout.column_rows)
		_check_on_rule(entry, rule, where + " " + entry.text)
		var words: Rect2 = _words(entry)
		var mark: Rect2 = book.entry_mark(index)
		var said: String = "%s %s %s mark %s" % [where, entry.text, words, mark]
		assert_bool(pages[0].encloses(words)).override_failure_message(said).is_true()
		assert_float(words.end.x).override_failure_message(said).is_less_equal(mark.position.x)
		assert_bool(Rect2(words.position + origin, words.size).intersects(pencil)).is_false()
	var line: Rect2 = _words(book.field)
	_check_on_rule(book.field, book.rule_y(_layout.name_rule), where + " line")
	var message: String = "%s line %s mark %s page %s" % [where, line, book.name_mark(), pages[1]]
	assert_bool(pages[1].encloses(line)).override_failure_message(message).is_true()
	assert_float(line.end.x).override_failure_message(message).is_less_equal(
		book.name_mark().position.x
	)
	assert_int(book.field.get_theme_font_size("font_size")).is_equal(_layout.name_size)
	var note: Rect2 = book.note.get_rect()
	message = "%s note %s page %s" % [where, note, pages[1]]
	assert_bool(pages[1].encloses(note)).override_failure_message(message).is_true()
	assert_bool(Rect2(note.position + origin, note.size).intersects(pencil)).is_false()
	_check_heads(book, where)
	for entry: Label in book.entries:
		assert_int(entry.get_theme_font_size("font_size")).is_equal(TextSize.px(_layout.entry_size))


## Each page's head inside its page, its baseline the same distance over the first words under
## it at every text size.
func _check_heads(book: RegisterBook, where: String) -> void:
	var pages: Array[Rect2] = book.pages()
	var firsts: Array[Control] = [book.entries[0], book.field]
	var gaps: Array[float] = [_layout.head_gap.x, _layout.head_gap.y]
	for index: int in book.heads().size():
		var head: Label = book.heads()[index]
		var words: Rect2 = _words(head)
		var held: bool = pages[0].encloses(words) or pages[1].encloses(words)
		assert_bool(held).override_failure_message("%s head %s" % [where, words]).is_true()
		var ascent: float = head.get_theme_font("font").get_ascent(
			head.get_theme_font_size("font_size")
		)
		var over: float = firsts[index].position.y - (head.position.y + ascent)
		(
			assert_float(over)
			. override_failure_message(
				"%s head %d stands %.1f over its page" % [where, index, over]
			)
			. is_equal_approx(gaps[index], 0.5)
		)


## Each seal inside its compartment's floor even when raised, its name inside its paper face,
## never under the standard size.
func _check_seals(tray: SealTray, where: String) -> void:
	for index: int in tray.seals.size():
		var seal: NameSeal = tray.seals[index]
		var floor_rect: Rect2 = tray.floor_rect(index)
		var stand: Rect2 = Rect2(seal.position, seal.size)
		var message: String = "%s seal %s at %s in %s" % [where, seal.surname, stand, floor_rect]
		(
			assert_bool(floor_rect.grow(ClipCheck.SLACK).encloses(stand))
			. override_failure_message(message)
			. is_true()
		)
		var raised: float = stand.position.y - _layout.seal_lift.y
		assert_float(raised).override_failure_message(message).is_greater_equal(
			floor_rect.position.y
		)
		var centre: Vector2 = (stand.get_center() - floor_rect.get_center()).abs()
		assert_bool(centre.x <= 0.5 and centre.y <= 0.5).override_failure_message(message).is_true()
		var label: Label = seal.words()
		var px: int = label.get_theme_font_size("font_size")
		var font: Font = label.get_theme_font("font")
		var wide: float = font.get_string_size(seal.surname, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var face: Rect2 = seal.face_rect()
		message = "%s seal %s name %.1f at %d in face %s" % [where, seal.surname, wide, px, face]
		assert_float(wide).override_failure_message(message).is_less_equal(face.size.x)
		assert_float(font.get_height(px)).override_failure_message(message).is_less_equal(
			face.size.y
		)
		assert_int(px).override_failure_message(message).is_greater_equal(_layout.seal_name_size)
		assert_float(minf(seal.size.x, seal.size.y)).is_greater_equal(MOST_SMALL)


## The notice centred where the Rules spread lies, its words and plate inside its border and
## clear of each other.
func _check_notice(notice: NoticeSheet, where: String) -> void:
	var paper: Rect2 = notice.paper().get_global_rect()
	var spread: Vector2 = TableDesk.DESK.spread.get_center()
	spread.y += (notice.size.y - CheatSheet.STAGE_TALL) / 2.0
	var off: Vector2 = (paper.get_center() - spread).abs()
	var message: String = "%s notice %s" % [where, paper]
	(
		assert_bool(off.x <= ClipCheck.SLACK and off.y <= ClipCheck.SLACK)
		. override_failure_message(message)
		. is_true()
	)
	var inside: Rect2 = notice.border().grow(-_layout.notice_pad + ClipCheck.SLACK)
	var pieces: Array[Rect2] = []
	for label: Label in notice.words:
		pieces.append(label.get_global_rect())
	pieces.append(notice.go_on.get_global_rect())
	for piece: Rect2 in pieces:
		message = "%s %s inside %s" % [where, piece, inside]
		assert_bool(inside.encloses(piece)).override_failure_message(message).is_true()
	_check_apart(pieces, where + " notice")


func _check_on_rule(words: Control, rule: float, where: String) -> void:
	var font: Font = words.get_theme_font("font")
	var px: int = words.get_theme_font_size("font_size")
	var baseline: float = words.position.y + font.get_ascent(px)
	var wanted: float = rule - TableDesk.DESK.ledger_rule_drop
	(
		assert_float(baseline)
		. override_failure_message("%s baseline %.1f, rule %.1f" % [where, baseline, rule])
		. is_equal_approx(wanted, ON_RULE)
	)


func _check_apart(rects: Array[Rect2], where: String) -> void:
	for first: int in rects.size():
		for second: int in range(first + 1, rects.size()):
			var message: String = "%s: %s overlaps %s" % [where, rects[first], rects[second]]
			(
				assert_bool(rects[first].intersects(rects[second]))
				. override_failure_message(message)
				. is_false()
			)


func _check_clips(desk: ArrivalDesk, rects: Array[Rect2], where: String) -> void:
	for clip: Rect2 in desk.glass.clip_rects():
		for rect: Rect2 in rects:
			var message: String = "%s: %s near clip %s" % [where, rect, clip]
			(
				assert_bool(clip.grow(CLIP_CLEAR).intersects(rect))
				. override_failure_message(message)
				. is_false()
			)


func _on_centre(x: float, where: String) -> void:
	var off: float = absf(x - TableDesk.centre_x())
	assert_float(off).override_failure_message("%s at %.1f" % [where, x]).is_less_equal(
		ClipCheck.SLACK
	)


## The text's own extent inside a single-line control, in its parent's pixels.
func _words(words: Control) -> Rect2:
	var font: Font = words.get_theme_font("font")
	var px: int = words.get_theme_font_size("font_size")
	var text: String = str(words.get("text"))
	var extent: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	return Rect2(words.position, Vector2(extent.x, font.get_height(px)))


func _painted(book: RegisterBook) -> Rect2:
	var painted: Rect2 = book.painted()
	painted.position += book.global_position
	return painted


func _thing(prop: PropButton) -> Rect2:
	var thing: Rect2 = prop.thing_rect()
	thing.position += prop.global_position
	return thing


func _pencil(desk: ArrivalDesk) -> Rect2:
	var picture: Control = desk.pencil().get_child(0) as Control
	return picture.get_global_transform() * Rect2(Vector2.ZERO, picture.size)
