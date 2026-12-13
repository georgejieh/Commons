extends WalkBase
## Playtest frames of the family's file, staged by hand in sandboxes restored afterwards: the
## books-corrected notices, the HUD and shops at late corruption stages, and the title's file
## stamp and history page. The run's figures are never changed.

const STAMP_STAGES: Array[int] = [0, 4, 9]
## The raised coupon figure and the lowered meter figure that the notices report.
const COUPONS: Vector2i = Vector2i(12, 120)
const FAMINE: Vector2i = Vector2i(40, 5)
const RAISE: int = 900
## Percentage by which the shop sandbox raises prices.
const PRICE_PERCENT: int = 50


## Takes the table's frames during the current round, then restores the run.
func table() -> void:
	var controller: Object = _controller()
	var loop: RunLoop = _loop()
	var snapshot: Dictionary = loop.record.to_dict()
	var previous_stage: int = ArtStages.stage_override
	app.call("show_screen", ScreenId.TABLE, true)
	await _frames(20)
	await _until(_idle)
	await _notice("file_notice_coupons", _raised_coupons())
	await _notice("file_notice_meter", _lowered_meter())
	await _notice("file_notice_seal", BooksCorrection.new())
	loop.state.books.dark.assign([RunCorrections.FAMINE, RunCorrections.NORM])
	controller.call("reseal_book")
	app.call("show_screen", ScreenId.TABLE, true)
	await _frames(20)
	await _until(_idle)
	var hud: Object = _part("hud")
	var quota: Object = hud.get("quota")
	_expect(not bool(hud.call("shows_meter", "famine")), "DARK FAMINE STILL SHOWN")
	_expect(str(quota.call("text")).contains(_none()), "DARK NORM SHOWS THE TARGET")
	await _shot("file_table_dark")
	loop.state.books.dark.clear()
	ArtStages.stage_override = ArtStages.FILED_STAGE
	app.call("show_screen", ScreenId.TABLE, true)
	await _frames(20)
	await _until(_idle)
	var ledger: Object = _part("ledger")
	var books: Control = ledger.get("books")
	_expect(books.is_visible_in_tree(), "NO SMALL LEDGER AT THE TABLE")
	await _shot("file_table_stage_10")
	ArtStages.stage_override = previous_stage
	await _restore(snapshot)


## Takes frames of the black market with raised prices and a dark Resentment, then both shops at
## the stage past the last. Starts from the state store and leaves it as found.
func store() -> void:
	var controller: Object = _controller()
	var loop: RunLoop = _loop()
	var books: RunBooks = loop.state.books
	var previous_dark: Array[String] = books.dark.duplicate()
	var previous_price: int = books.price_percent
	var previous_stage: int = ArtStages.stage_override
	books.price_percent = PRICE_PERCENT
	books.dark.assign([RunCorrections.RESENTMENT])
	controller.call("reseal_book")
	app.call("show_screen", ScreenId.BLACK_MARKET)
	await _frames(30)
	var market: Node = _current()
	var count: Label = member(market, "resentment")
	_expect(count.text == _none(), "DARK RESENTMENT SHOWN AS %s" % count.text)
	await _shot("file_shop_dark")
	books.dark.assign(previous_dark)
	books.price_percent = previous_price
	ArtStages.stage_override = ArtStages.FILED_STAGE
	invoke(market, "refresh")
	await _frames(10)
	var market_books: Control = member(market, "books")
	_expect(market_books.is_visible_in_tree(), "NO SMALL LEDGER IN MARKET")
	await _shot("file_market_stage_10")
	app.call("back")
	await _frames(30)
	var shop: Node = _current()
	var shop_books: Control = member(shop, "books")
	_expect(shop_books.is_visible_in_tree(), "NO SMALL LEDGER IN STORE")
	await _shot("file_store_stage_10")
	ArtStages.stage_override = previous_stage
	controller.call("reseal_book")
	app.call("show_screen", ScreenId.STORE, true)
	await _frames(30)


## Takes frames of the title's stamp at three stages and the history page, for a profile with
## two file entries. The playtest restores the profile's files afterwards.
func meta(profile: SaveService) -> void:
	var data: ProfileData = ProfileData.new()
	data.file.append(_entry(FileEntry.BOOK, 2, 3, 7, {"coupons": 120.0, "famine": 5.0}))
	data.file.append(_entry(FileEntry.SEAL, 3, 1, 0, {}))
	Profile.write(profile, data)
	var previous_stage: int = ArtStages.stage_override
	for stage: int in STAMP_STAGES:
		ArtStages.stage_override = stage
		app.call("show_screen", ScreenId.TITLE, true)
		await _frames(20)
		_check_stamp(_current())
		await _shot("file_title_stage_%d" % stage)
	ArtStages.stage_override = previous_stage
	app.call("show_screen", ScreenId.VILLAGE_HISTORY)
	await _frames(30)
	var page: Node = _current()
	var lines: PackedStringArray = page.call("file_lines")
	_expect(lines.size() == data.file.size() + 1, "FILE PAGE HOLDS %d LINES" % lines.size())
	await _shot("file_history")
	app.call("back")
	await _frames(20)


## Checks that the file's stamp on the title does not cover the title or any button, except the
## first board, which holds the stamp's foot and is drawn over it.
func _check_stamp(title: Node) -> void:
	var stamp: Control = title.call("stamp")
	if stamp == null:
		_fail("NO STAMP ON THE TITLE")
		return
	var corners: PackedVector2Array = stamp.call("corners_on_screen")
	var area: Rect2 = Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		area = area.expand(corner)
	var boards: Array = title.call("boards")
	for found: Node in title.find_children("*", "Control", true, false):
		var control: Control = found as Control
		if control == stamp or not control.is_visible_in_tree():
			continue
		if control == boards[0]:
			_expect(stamp.get_index() < control.get_index(), "STAMP OVER THE BOARD THAT HOLDS IT")
		elif control is Button or control is TitleWord:
			_expect(
				not area.intersects(control.get_global_rect()), "STAMP COVERS %s" % control.name
			)


## Sends one notice to the table like a live controller event, photographs it, acknowledges it
## with the accept key and checks the table's event queue resumes.
func _notice(frame_name: String, correction: BooksCorrection) -> void:
	var controller: Object = app.get("controller")
	var notice: Object = app.get("notice")
	var event: RunEvent = RunEvent.new(RunEvent.Type.BOOKS_CORRECTED, 0, 1)
	event.correction = correction
	controller.emit_signal("event_emitted", event)
	await _frames(10)
	_expect(bool(notice.call("is_showing")), "NO NOTICE FOR %s" % frame_name)
	var events: Node = _part("player")
	_expect(events != null and not events.is_processing(), "TABLE NOT HELD BY %s" % frame_name)
	await _shot(frame_name)
	await _press_key(KEY_ENTER)
	_expect(not bool(notice.call("is_showing")), "NOTICE %s NOT ACKNOWLEDGED" % frame_name)
	_expect(events != null and events.is_processing(), "TABLE STILL HELD AFTER %s" % frame_name)


func _raised_coupons() -> BooksCorrection:
	var correction: BooksCorrection = BooksCorrection.new()
	correction.add(RunCorrections.COUPONS, COUPONS.x, COUPONS.y)
	correction.norm_added = RAISE
	correction.price_added = RAISE
	return correction


func _lowered_meter() -> BooksCorrection:
	var correction: BooksCorrection = BooksCorrection.new()
	correction.add(RunCorrections.FAMINE, FAMINE.x, FAMINE.y)
	correction.dark.append(RunCorrections.FAMINE)
	return correction


static func _entry(
	detector: String, generation: int, year: int, quota: int, figures: Dictionary
) -> FileEntry:
	var entry: FileEntry = FileEntry.new()
	entry.detector = detector
	entry.run_id = "playtest-file-%d" % generation
	entry.generation = generation
	entry.year = year
	entry.quota = quota
	for figure: String in figures:
		entry.figures[figure] = float(figures[figure])
	entry.key = "playtest:%s:%d" % [detector, generation]
	return entry


func _none() -> String:
	return tr("figure.none_reported")
