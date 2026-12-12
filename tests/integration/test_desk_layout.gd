extends GdUnitTestSuite
## Where the desk's things lie against each other (ADR 0046): the pencil never over the
## ledger's words in any pose at any text size; the controls on one grid of equal labels
## that does not move with what is shown; the paperweight on the first leaflet's corner
## and off its words; a villager's scrap tucked under the card, round its words (the
## landlord's placard is test_desk_grid's); every page of the Rules booklet at least a
## third full, its dead page corners lying flat; the Quota's count on
## its paper at every text size; the trick's cards near the hand's size and inside the
## trick; the left stack's even gaps and the notice's even sides.

const SEEDS: Array[int] = [3, 5, 7]
## The gaps down the left stack, from the leaflets to the notice to the strip.
const STACK_GAP: float = 12.0

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", false)
	_app = AppKit.make(self)
	_app.new_run(SEEDS[0])


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Saves.run_service().delete()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


## The table with a Campaign held, so its leaflet lies under the paperweight.
func _table_with_campaign() -> TableScreen:
	_app.controller.run_loop().state.inventory.consumables.assign(["mutual_aid"])
	var table: TableScreen = await _table()
	table.campaigns.refresh()
	for _frame: int in 3:
		await await_idle_frame()
	return table


func test_no_ledger_word_meets_the_pencil_in_any_pose_at_any_text_size() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		var ledger: Ledger = table.ledger
		ledger.start_round(1)
		for play: int in Ledger.MAX_PLAYS + 1:
			ledger.set_pending(tr("pattern.airplane_pair"))
			ledger.add_play(play % 3, 888.0, 50.0, 12.5, 99999.0)
		await await_idle_frame()
		await await_idle_frame()
		var words: Array[Rect2] = WordBox.all_in(ledger)
		assert_bool(words.is_empty()).is_false()
		var pencil: DeskToy = null
		for toy: DeskToy in table.desk.toys:
			if toy.kind == ThingMotion.Kind.TAP:
				pencil = toy
		var thing: Control = pencil.target()
		for step: int in 21:
			pencil.mover.at(ThingMotion.Kind.TAP, float(step) / 20.0)
			var drawn: Rect2 = thing.get_global_transform() * Rect2(Vector2.ZERO, thing.size)
			for box: Rect2 in words:
				var where: String = "text size %d at %d: %s" % [level, step, box]
				assert_bool(drawn.intersects(box)).override_failure_message(where).is_false()
		pencil.mover.at(ThingMotion.Kind.TAP, 1.0)


func test_the_controls_stand_on_one_grid_that_holds_still() -> void:
	var table: TableScreen = await _table()
	var actions: ActionBar = table.actions
	actions.show_bidding(false)
	actions.show_sit_out(false)
	await await_idle_frame()
	var shown: Array[PropButton] = [
		actions.play, actions.pass_turn, actions.hint, actions.sort, actions.rules
	]
	var plates: Dictionary[PropButton, Rect2] = {}
	for button: PropButton in shown:
		plates[button] = button.get_global_transform() * button.plate_rect()
	# Every label the same size; each row's labels on one line.
	for button: PropButton in shown:
		assert_vector(plates[button].size).override_failure_message(button.text).is_equal(
			plates[actions.play].size
		)
	assert_float(plates[actions.pass_turn].position.y).is_equal(plates[actions.play].position.y)
	assert_float(plates[actions.rules].position.y).is_equal(plates[actions.sort].position.y)
	# Each thing centred over its label, its foot thing_foot above it.
	for button: PropButton in shown:
		var thing: Rect2 = button.thing_rect()
		var plate: Rect2 = button.plate_rect()
		var named: String = button.text
		assert_float(thing.get_center().x).override_failure_message(named).is_equal_approx(
			plate.get_center().x, 0.5
		)
		(
			assert_float(plate.position.y - thing.end.y)
			. override_failure_message(named)
			. is_equal_approx(TableDesk.DESK.thing_foot, 0.5)
		)
	# The rows stand the same gap apart.
	var rows: Array[Rect2] = []
	for button: PropButton in [actions.play, actions.sit_out, actions.sort]:
		rows.append((button.get_parent() as Control).get_global_rect())
	var first_gap: float = rows[1].position.y - rows[0].end.y
	assert_float(rows[2].position.y - rows[1].end.y).is_equal_approx(first_gap, 0.5)
	# The dish coming and the spectacles going move nothing else.
	actions.show_sit_out(true)
	actions.hint.visible = false
	await await_idle_frame()
	for button: PropButton in [actions.play, actions.pass_turn, actions.sort, actions.rules]:
		var now: Rect2 = button.get_global_transform() * button.plate_rect()
		assert_object(now).override_failure_message(button.text).is_equal(plates[button])
	var dish: Rect2 = actions.sit_out.get_global_transform() * actions.sit_out.plate_rect()
	assert_vector(dish.size).is_equal(plates[actions.play].size)
	assert_float(dish.position.y).is_equal(plates[actions.hint].position.y)


func test_the_paperweight_holds_the_first_leaflet_by_its_corner_off_its_words() -> void:
	var table: TableScreen = await _table_with_campaign()
	var tray: CampaignTray = table.campaigns.tray
	assert_bool(tray.is_visible_in_tree()).is_true()
	var weight: Rect2 = table.campaigns.paperweight.target().get_global_rect()
	var slip: Rect2 = tray.leaflet(0).get_global_rect()
	var on: float = weight.intersection(slip).get_area()
	assert_float(on).is_greater_equal(weight.get_area() / 2.0)
	# At the top right corner.
	assert_float(weight.get_center().x).is_greater(slip.get_center().x)
	assert_float(weight.position.y).is_less(slip.position.y)
	for words: Rect2 in WordBox.all_in(tray.leaflet(0)):
		assert_bool(weight.intersects(words)).override_failure_message(str(words)).is_false()


func test_a_villagers_scrap_is_tucked_under_the_card_round_its_words() -> void:
	for level: int in [0, TextSize.count() - 1]:
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		for seat: int in table.seats:
			var panel: SeatPanel = table.seats[seat]
			var lines: int = 1
			for line: String in ["Pass.", _longest_speech()]:
				panel.say(line)
				await await_idle_frame()
				await await_idle_frame()
				_check_scrap(panel, "size %d seat %d, %s" % [level, seat, line], lines)
				lines += 1


## Every line a villager says for itself, from the shared book's ordinary and conditioned
## pools and each family's own, stands on the scrap at the Largest text in both windows in
## two lines at the most at its seat's full type, so none is set smaller to fit. The
## slogans and the work team's lines are held by test_text_size_families.
func test_every_villager_line_stands_on_two_lines_at_the_largest_text() -> void:
	var books: Array[SpeechBook] = [TableSpeech.BOOK]
	var families: Array[FamilyDef] = []
	families.append_array(RunDefaults.VILLAGE.families)
	families.append_array(RunDefaults.VILLAGE.youth_templates)
	for family: FamilyDef in families:
		if family.speech != null:
			books.append(family.speech)
	var was: Vector2i = get_tree().root.size
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	for screen: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen
		var table: TableScreen = await _table()
		for seat: int in table.seats:
			var speech: SeatSpeech = table.seats[seat].speech_line
			for book: SpeechBook in books:
				for line: SpeechLine in book.lines:
					if line.mood == SpeechBook.SLOGAN:
						continue
					table.seats[seat].say(tr(line.text_key).format({"count": 16}))
					await await_idle_frame()
					var where: String = "%s at seat %d on %s" % [line.text_key, seat, screen]
					var px: int = speech.get_theme_font_size("font_size")
					assert_int(px).override_failure_message(where).is_equal(speech.type_size())
					var lines: int = speech.get_line_count()
					assert_int(lines).override_failure_message(where).is_less_equal(
						SeatSpeech.LINES
					)
	get_tree().root.size = was


## The longest thing a villager says, which takes two lines on the scrap.
func _longest_speech() -> String:
	var longest: String = ""
	for line: String in TableWorstCase.speech_lines():
		if line.length() > longest.length():
			longest = line
	return longest


## Checks one scrap against its card and its words, and that it stands as tall as lines.
func _check_scrap(panel: SeatPanel, where: String, lines: int) -> void:
	var speech: SeatSpeech = panel.speech_line
	var paper: Control = speech.get_parent() as Control
	var scrap: Rect2 = paper.get_global_rect()
	var card: Rect2 = panel.card.get_global_rect()
	var words: Rect2 = WordBox.of(speech)
	var font: Font = speech.get_theme_font("font")
	var px: int = speech.get_theme_font_size("font_size")
	var torn: Vector3 = TableDesk.DESK.scrap_edge
	assert_float(scrap.size.x).override_failure_message(where).is_between(
		TableDesk.DESK.scrap_least, card.size.x
	)
	# Under the card, its top hidden by 8 to 12 px.
	assert_int(paper.get_index()).is_less(panel.card.get_index())
	assert_float(card.end.y - scrap.position.y).override_failure_message(where).is_between(
		8.0, 12.0
	)
	# The capitals 10 to 14 px under the card, the last baseline 10 to 16 px over the torn
	# foot, and as much paper at the left of the words as at their right.
	var caps: float = words.position.y + WordBox.cap_drop(font, px) - card.end.y
	assert_float(caps).override_failure_message(where).is_between(10.0, 14.0)
	var baseline: float = words.end.y - font.get_descent(px)
	var under: float = scrap.end.y - torn.z - baseline
	assert_float(under).override_failure_message(where).is_between(10.0, 16.0)
	var left: float = words.position.x - scrap.position.x - torn.x
	var right: float = scrap.end.x - torn.y - words.end.x
	assert_float(left).override_failure_message(where).is_equal_approx(right, 2.0)
	# As tall as its lines.
	assert_int(speech.get_line_count()).override_failure_message(where).is_equal(lines)
	var margins: Vector4 = speech.inset(px)
	var tall: float = margins.y + speech.lines_tall(lines, px) + margins.w
	assert_float(scrap.size.y).override_failure_message(where).is_equal_approx(tall, 1.0)


func test_every_booklet_page_is_a_third_full_and_its_dead_corners_lie_flat() -> void:
	# The booklet lies open at once, so where it lies is read at rest.
	Settings.set_value("reduced_motion", true)
	var table: TableScreen = await _table()
	var booklet: CheatSheet = table.cheat_sheet
	booklet.toggle(_app.controller)
	await await_idle_frame()
	var desk: DeskTop = TableDesk.DESK
	var room: float = desk.spread.size.y - desk.page_margin.y - desk.page_margin.w
	for spread: int in booklet.spreads():
		booklet.turn_to(spread)
		await await_idle_frame()
		var pages: Array[Control] = booklet.pages()
		assert_int(pages.size()).override_failure_message("spread %d" % spread).is_equal(2)
		for page: Control in pages:
			var tall: float = page.get_combined_minimum_size().y
			var where: String = "spread %d: %.0f of %.0f" % [spread, tall, room]
			assert_float(tall).override_failure_message(where).is_greater_equal(room / 3.0)
		var corners: Array[PageCorner] = booklet.corners()
		assert_bool(corners[0].turned_up()).is_equal(spread > 0)
		assert_bool(corners[1].turned_up()).is_equal(spread < booklet.spreads() - 1)
		for corner: PageCorner in corners:
			assert_float(minf(corner.size.x, corner.size.y)).is_greater_equal(56.0)
	# A corner's arrow, drawn only where a page can be turned, reads at 3:1 and 18 px.
	var ink: float = Contrast.ratio(ScreenKit.INK, PageCorner.underside())
	assert_float(ink).is_greater_equal(3.0)
	assert_int(PageCorner.arrow_px()).is_greater_equal(18)
	# Close lies on the wood under the book, under its cover.
	var book: Rect2 = booklet.sheet_rect()
	var close: Rect2 = booklet.close_button().get_global_rect()
	assert_float(close.position.y).is_greater_equal(book.end.y + desk.cover)
	assert_float(close.get_center().x).is_equal_approx(book.get_center().x, 1.0)
	# The top rank is never left alone on a line.
	var top: String = RulesPages.rank_order(_app.controller.table.player_table().rank_map)[-1]
	assert_str(booklet.rank_order_text()).ends_with(RulesPages.NBSP + "<" + RulesPages.NBSP + top)
	booklet.shut()


func test_the_quota_count_stands_on_its_paper_at_every_text_size() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		var quota: QuotaBar = table.hud.quota
		var paper: Rect2 = (quota.get_parent().get_parent() as Control).get_global_rect()
		for words: Rect2 in WordBox.all_in(quota):
			var where: String = "text size %d: %s in %s" % [level, words, paper]
			assert_bool(paper.encloses(words)).override_failure_message(where).is_true()


## The calendar's painted leaf keeps calendar_pad (14 px) each side of the longest place the
## run can show, at every text size, and the words never outgrow their room.
func test_the_calendar_keeps_room_each_side_of_its_words() -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var part: RoomPart = RoomKit.part(RoomParts.CALENDAR)
	var art: float = RoomKit.art(RoomParts.CALENDAR).get_height() - part.bleed.y - part.bleed.w
	var pad: float = TableDesk.DESK.calendar_pad
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = await _table()
		var status: Label = table.hud.status
		var calendar: Rect2 = (status.get_parent() as Control).get_global_rect()
		var plate: Vector4 = (TableDesk.DESK.calendar_plate - part.bleed) * calendar.size.y / art
		var leaf: Rect2 = calendar.grow_individual(-plate.x, 0.0, -plate.z, 0.0)
		var room: Rect2 = status.get_global_rect()
		var where: String = "text size %d: %s in %s" % [level, room, leaf]
		(
			assert_float(room.position.x - leaf.position.x)
			. override_failure_message(where)
			. is_greater_equal(pad - ClipCheck.SLACK)
		)
		assert_float(leaf.end.x - room.end.x).override_failure_message(where).is_greater_equal(
			pad - ClipCheck.SLACK
		)
		for line: String in RunPlace.lines(_app.max_rounds()):
			var wide: float = (
				font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, TableHud.STATUS_SIZE).x
			)
			assert_float(wide).override_failure_message("%s: %s" % [where, line]).is_less_equal(
				room.size.x
			)
		var type: int = status.get_theme_font_size("font_size")
		var shown: float = font.get_string_size(status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, type).x
		assert_float(shown).override_failure_message(where).is_less_equal(room.size.x)


func test_the_tricks_cards_are_near_the_hands_size_and_inside_the_trick() -> void:
	var table: TableScreen = await _table()
	table.motion.set_still(true)
	table.pile.clear()
	table.pile.show_play(TableWorstCase.cards(TableWorstCase.PLAY_IDS), table.pile.global_position)
	await await_idle_frame()
	var pile: TrickPile = table.pile
	var area: Rect2 = pile.get_global_rect()
	# A card in the hand as it is drawn, unlifted.
	var held: Array[Node] = table.hand_view.find_children("*", "CardView", true, false)
	assert_bool(held.is_empty()).is_false()
	var hand_card: CardView = held[0] as CardView
	var hand_wide: float = hand_card.size.x * hand_card.get_global_transform().get_scale().x
	for view: CardView in pile.top_views():
		var wide: float = view.size.x * view.get_global_transform().get_scale().x
		(
			assert_float(wide)
			. override_failure_message("%.1f of %.1f" % [wide, hand_wide])
			. is_greater_equal(hand_wide * 0.8 - 0.01)
		)
	for drawn: Rect2 in pile.drawn_rects():
		assert_bool(area.encloses(drawn)).override_failure_message(str(drawn)).is_true()


func test_the_left_stack_stands_evenly_and_the_notice_sits_in_its_middle() -> void:
	var table: TableScreen = await _table_with_campaign()
	var slip: Rect2 = table.campaigns.tray.leaflet(0).get_global_rect()
	var notice: Rect2 = table.dressing.notice_rect()
	var strip: Rect2 = table.desk.you_strip.get_global_rect()
	var gaps: String = "slip %s, notice %s, strip %s" % [slip, notice, strip]
	var over: float = notice.position.y - slip.end.y
	assert_float(over).override_failure_message(gaps).is_equal_approx(STACK_GAP, 1.0)
	var under: float = strip.position.y - notice.end.y
	assert_float(under).override_failure_message(gaps).is_equal_approx(STACK_GAP, 1.0)
	var words: Array[Rect2] = WordBox.all_in(table.dressing.notice_paper)
	assert_bool(words.is_empty()).is_false()
	for box: Rect2 in words:
		var left: float = box.position.x - notice.position.x
		var right: float = notice.end.x - box.end.x
		assert_float(left).is_equal_approx(right, 1.0)
		assert_float(minf(left, right)).is_greater_equal(DreadDressing.NOTICE_SIDE - 1.0)
