extends GdUnitTestSuite
## The board's grid (ADR 0046, the 2026-12-06 amendment), at every text size on both
## windows: the seats, the papers under the left seat and the right seat's rules slip and
## the prompt's slip on the board's left and right lines; the play, the kitty, the claim
## sheet, the audit slip, a callout and the tutor's slip on its centre line; and every
## corner bracket whole on screen with nothing within 8 px of it.

## The least gap between any piece on the table and a corner bracket.
const BRACKET_CLEAR: float = 8.0
## How many cards each staged play holds: a single, a pair, a straight, a long chain and
## the longest play there is.
const PLAYS: Array[int] = [1, 2, 5, 12, 20]
## The worst case's run (test_table_worst_case).
const WORST_SEED: int = 4301

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


## The table with a Campaign held and the strip saying the most it does.
func _table(level: int, screen: Vector2i) -> TableScreen:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	_app.controller.run_loop().state.inventory.consumables.assign(["mutual_aid"])
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	table.motion.set_still(true)
	table.campaigns.refresh()
	var you: Label = table.you
	you.text = TableWorstCase.widest(you, TableWorstCase.texts_of("table.you."))
	for _frame: int in 4:
		await await_idle_frame()
	return table


func _on_line(where: String, piece: String, got: float, line: float) -> void:
	var seen: String = "%s: %s at %.1f, the line at %.1f" % [where, piece, got, line]
	assert_float(got).override_failure_message(seen).is_equal_approx(line, ClipCheck.SLACK)


func test_the_outer_lines_hold_the_seats_and_the_papers_beside_them() -> void:
	var left: float = TableDesk.left_line()
	var right: float = TableDesk.right_line()
	var glass: Rect2 = TableDesk.DESK.glass
	assert_float(left - glass.position.x).is_equal(TableDesk.DESK.margin)
	assert_float(glass.end.x - right).is_equal(TableDesk.DESK.margin)
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "size %d %s" % [level, screen]
			var west: Rect2 = table.seats[Seats.LEFT].card.get_global_rect()
			var east: Rect2 = table.seats[Seats.RIGHT].card.get_global_rect()
			_on_line(where, "left seat", west.position.x, left)
			_on_line(
				where,
				"Campaign leaflet",
				table.campaigns.tray.leaflet(0).get_global_rect().position.x,
				left
			)
			# The notice is taken down where the left column needs its room.
			var notice: Rect2 = table.dressing.notice_rect()
			if notice.has_area():
				_on_line(where, "brigade notice", notice.position.x, left)
			_on_line(where, "role strip", table.desk.you_strip.get_global_rect().position.x, left)
			_on_line(where, "right seat", east.end.x, right)
			var rules: Rect2 = table.debuffs.get_global_rect()
			_on_line(where, "rules slip", rules.end.x, right)
			_on_line(where, "rules slip's width", rules.size.x, east.size.x)
			_on_line(where, "prompt slip", table.actions.slip_rect().end.x, right)
			# The seats mirror: equal margins, and the gap between them on the centre line.
			_on_line(
				where, "left margin", west.position.x - glass.position.x, glass.end.x - east.end.x
			)
			_on_line(
				where,
				"gap between the seats",
				(west.end.x + east.position.x) / 2.0,
				TableDesk.centre_x()
			)


## The middle across of the rects as drawn, merged.
func _middle(rects: Array[Rect2]) -> float:
	var whole: Rect2 = rects[0]
	for rect: Rect2 in rects:
		whole = whole.merge(rect)
	return whole.get_center().x


func test_the_centre_line_holds_the_play_the_kitty_the_sheets_and_the_callout() -> void:
	var centre: float = TableDesk.centre_x()
	assert_float(centre).is_equal(TableDesk.DESK.glass.get_center().x)
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var where: String = "size %d %s" % [level, screen]
			var pile: TrickPile = table.pile
			# Every play, whatever its length and whoever made it, centred: its turn and
			# height vary, never its middle.
			for count: int in PLAYS:
				for first: int in [100, 137, 171]:
					pile.clear()
					var cards: Array[CardInstance] = TableWorstCase.cards(first).slice(0, count)
					pile.show_play(cards, Vector2(TableDesk.left_line(), 200.0))
					await await_idle_frame()
					_on_line(
						"%s, a play of %d" % [where, count],
						"its cards",
						_middle(pile.drawn_rects()),
						centre
					)
			var kitty: KittyShow = auto_free(KittyShow.new())
			table.moments.add_child(kitty)
			kitty.show_cards(pile, TableWorstCase.cards(100).slice(0, 3), true, Vector2.ZERO)
			await await_idle_frame()
			_on_line(where, "the kitty's cards", _middle(pile.drawn_rects()), centre)
			_on_line(where, "the kitty's name", kitty.get_global_rect().get_center().x, centre)
			pile.clear()
			var need: NeedPanel = table.need_panel
			need.ask(1900, "Wang", 0.15)
			await TestWait.still(self, need.get_global_rect, "the claim sheet to settle")
			_on_line(where, "Split the Commons", need.get_global_rect().get_center().x, centre)
			need.visible = false
			var audit: AuditSlip = table.moments.slip
			audit.claim(Seats.PLAYER, 10)
			audit.claim(Seats.RIGHT, 10)
			await TestWait.still(self, audit.get_global_rect, "the audit slip to settle")
			_on_line(where, "the audit slip", audit.get_global_rect().get_center().x, centre)
			audit.clear()
			var callout: Callout = table.moments.callout
			callout.shout("Bomb!", Callout.Tier.TAKEOVER, ScreenKit.RED, "Zhao")
			await await_idle_frame()
			_on_line(where, "a callout", callout.text_rect().get_center().x, centre)
			var slip: TutorialSlip = auto_free(TutorialSlip.new())
			table.add_child(slip)
			assert_bool(table.tutorial.tutorial_place(slip)).is_true()
			await await_idle_frame()
			_on_line(where, "the tutor's slip", slip.get_global_rect().get_center().x, centre)


func test_every_corner_bracket_shows_whole_and_nothing_comes_near_one() -> void:
	# A run whose deal the worst case can take the landlord's seat in.
	_app.new_run(WORST_SEED)
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = await TableWorstCase.open(_app, self)
			TableWorstCase.fill(_app, table, {"intel": true, "armed": true})
			for _frame: int in 4:
				await await_idle_frame()
			var seen: Rect2 = get_tree().root.get_visible_rect()
			var pieces: Dictionary[String, Rect2] = TableWorstCase.pieces(table)
			# The rack is the wood the glass's top edge meets, not a piece on the board; the
			# hand's cards lean, so each is seen as drawn (_hand_near).
			pieces.erase("hud")
			pieces.erase("hand")
			pieces["prompt slip"] = table.actions.slip_rect()
			var brackets: Array[Rect2] = table.desk.glass.clip_rects()
			assert_int(brackets.size()).is_equal(8)
			for bracket: Rect2 in brackets:
				var where: String = "size %d %s: bracket %s" % [level, screen, bracket]
				(
					assert_bool(seen.encloses(bracket))
					. override_failure_message(where + " cut")
					. is_true()
				)
				var near: Rect2 = bracket.grow(BRACKET_CLEAR - ClipCheck.SLACK)
				for piece: String in pieces:
					var rect: Rect2 = pieces[piece]
					var on: bool = rect.has_area() and rect.intersects(near)
					(
						assert_bool(on)
						. override_failure_message("%s near %s %s" % [where, piece, rect])
						. is_false()
					)
				(
					assert_bool(_hand_near(table, near))
					. override_failure_message(where + " near the hand")
					. is_false()
				)


## True if any card of the hand, as drawn, turned in its fan, lies on area.
func _hand_near(table: TableScreen, area: Rect2) -> bool:
	var box: PackedVector2Array = [
		area.position,
		Vector2(area.end.x, area.position.y),
		area.end,
		Vector2(area.position.x, area.end.y)
	]
	for child: Node in table.hand_view.get_children():
		var card: CardView = child as CardView
		if card == null or not card.visible:
			continue
		var xform: Transform2D = card.get_global_transform()
		var shape: PackedVector2Array = [
			xform * Vector2.ZERO,
			xform * Vector2(card.size.x, 0.0),
			xform * card.size,
			xform * Vector2(0.0, card.size.y),
		]
		if not Geometry2D.intersect_polygons(shape, box).is_empty():
			return true
	return false
