extends GdUnitTestSuite
## The board's grid (ADR 0046, the 2026-12-06 amendment), at every text size on both
## windows: the seats, the papers under the left seat and the right seat's rules slip and
## the prompt's slip on the board's left and right lines, the seats and the right's papers
## by their paint; the play, the kitty, the claim
## sheet, the audit slip, a callout and the tutor's slip on its centre line; every corner
## bracket whole on screen with nothing within 8 px of it; the seat cards' rows level in
## every state; and the landlord's placard in the role row's band and nothing else.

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
			# The seats and the right's papers meet the lines by their paint (fix 10: the
			# right card's art ended 2 px short of the line its box ended on).
			var west: Rect2 = ArtSilhouette.on_screen(table.seats[Seats.LEFT].card)
			var east: Rect2 = ArtSilhouette.on_screen(table.seats[Seats.RIGHT].card)
			_on_line(where, "left seat's paint", west.position.x, left)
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
			_on_line(where, "right seat's paint", east.end.x, right)
			var rules: Rect2 = ArtSilhouette.on_screen(table.debuffs)
			_on_line(where, "rules slip's paint", rules.end.x, right)
			# Its paper is painted to its edges: as wide as the card's paint over it.
			_on_line(where, "rules slip's painted left", rules.position.x, east.position.x)
			_on_line(
				where,
				"rules slip's width",
				table.debuffs.get_global_rect().size.x,
				table.seats[Seats.RIGHT].card.size.x
			)
			var prompt: Control = table.actions.reading.get_parent() as Control
			_on_line(where, "prompt slip's paint", ArtSilhouette.on_screen(prompt).end.x, right)
			# The seats mirror, paint to paint: equal margins, and the gap between them on
			# the centre line.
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


## Each seat's rows: the name's cap top, the count's baseline and the role row's band.
func _rows(panel: SeatPanel) -> Vector4:
	var name_label: Label = panel.name_label
	var name_px: int = name_label.get_theme_font_size("font_size")
	var cap: float = WordBox.cap_drop(name_label.get_theme_font("font"), name_px)
	var count: Label = panel.count
	var count_px: int = count.get_theme_font_size("font_size")
	var ascent: float = count.get_theme_font("font").get_ascent(count_px)
	var band: Rect2 = panel.role.get_global_rect()
	return Vector4(
		name_label.get_global_position().y + cap,
		count.get_global_position().y + ascent,
		band.position.y,
		band.size.y
	)


## The seats' rows stand level in every state, the landlord's or not, its count high or at
## its last card, and the role row's band is SeatPlacard.band_height(), 40 px at Standard.
func test_the_seat_cards_rows_stand_level_in_every_state() -> void:
	var rows: PackedStringArray = ["name's cap top", "count's baseline", "band's top", "band"]
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			var west: SeatPanel = table.seats[Seats.LEFT]
			var east: SeatPanel = table.seats[Seats.RIGHT]
			var band: float = SeatPlacard.band_height()
			if level == 0:
				assert_float(band).is_equal(40.0)
			for landlord: int in [Seats.NONE, Seats.LEFT, Seats.RIGHT]:
				for cards: int in [17, 1]:
					for panel: SeatPanel in [west, east]:
						panel.set_count(cards)
						if landlord == Seats.NONE:
							panel.set_open()
						else:
							panel.set_role(panel.seat == landlord, panel.seat != landlord)
					for _frame: int in 3:
						await await_idle_frame()
					var where: String = (
						"size %d %s landlord %d, %d cards" % [level, screen, landlord, cards]
					)
					var left: Vector4 = _rows(west)
					var right: Vector4 = _rows(east)
					for row: int in rows.size():
						var seen: String = (
							"%s: %s %.1f against %.1f" % [where, rows[row], left[row], right[row]]
						)
						assert_float(left[row]).override_failure_message(seen).is_equal_approx(
							right[row], ClipCheck.SLACK
						)
					assert_float(left.w).override_failure_message(where).is_equal_approx(
						band, ClipCheck.SLACK
					)


## The landlord's placard takes the role row's band and nothing else, at every text size
## on both windows, on either seat, with the longest role line on the other card: its top
## role_gap or more under the fan's foot as drawn, its left edge on the ink of the name's
## first letter, inside the band, its word centred on it and its capitals' middle the other
## card's role line's, that line centred in the same band, and its shadow
## placard_rule_clear inside the card's red rule, none of it left of the board; its word
## never smaller than the other role line at the same text size.
func test_the_placard_takes_the_role_row_and_nothing_else() -> void:
	var desk: DeskTop = TableDesk.DESK
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var table: TableScreen = await _table(level, screen)
			for landlord: int in [Seats.LEFT, Seats.RIGHT]:
				for seat: int in table.seats:
					var panel: SeatPanel = table.seats[seat]
					panel.set_count(17)
					panel.set_role(seat == landlord, seat != landlord)
					if seat != landlord:
						var role: Label = panel.role
						panel.set_bid(
							TableWorstCase.widest(role, TableWorstCase.role_lines(), true)
						)
				for _frame: int in 3:
					await await_idle_frame()
				var where: String = "size %d %s landlord %d" % [level, screen, landlord]
				var worn: SeatPanel = table.seats[landlord]
				var other: SeatPanel = table.seats[
					Seats.RIGHT if landlord == Seats.LEFT else Seats.LEFT
				]
				var board: Rect2 = worn.placard.get_global_rect()
				var band: Rect2 = worn.role.get_global_rect()
				var seen: String = "%s: placard %s, band %s" % [where, board, band]
				var fan_foot: float = worn.fan.get_global_rect().end.y + worn.fan.overhang()
				(
					assert_float(board.position.y - fan_foot)
					. override_failure_message(seen)
					. is_greater_equal(desk.role_gap - 0.01)
				)
				var named: Label = worn.name_label
				var first: Vector2 = WordBox.bearings(
					named.get_theme_font("font"),
					named.get_theme_font_size("font_size"),
					named.text.left(1)
				)
				var ink: float = named.get_global_position().x + first.x
				_on_line(seen, "its left edge, on the name's ink", board.position.x, ink)
				assert_float(board.size.y).override_failure_message(seen).is_less_equal(
					band.size.y + 0.01
				)
				(
					assert_bool(band.grow(0.01).encloses(board))
					. override_failure_message(seen)
					. is_true()
				)
				var font: Font = worn.banner.get_theme_font("font")
				var px: int = worn.banner.get_theme_font_size("font_size")
				var drop: float = WordBox.cap_drop(font, px)
				var caps: float = worn.banner.get_global_position().y + drop
				caps += (font.get_ascent(px) - drop) / 2.0
				_on_line(seen, "its word's capitals' middle", caps, board.get_center().y)
				var role_font: Font = other.role.get_theme_font("font")
				var role_px: int = other.role.get_theme_font_size("font_size")
				var role_drop: float = WordBox.cap_drop(role_font, role_px)
				var role_caps: float = WordBox.of(other.role).position.y + role_drop
				role_caps += (role_font.get_ascent(role_px) - role_drop) / 2.0
				_on_line(seen, "the other role line's capitals' middle", caps, role_caps)
				# The word is never smaller than the other card's role line.
				assert_int(px).override_failure_message(seen).is_greater_equal(role_px)
				# The other card's role line stands in the same band, centred in it.
				var line: Rect2 = other.role.get_global_rect()
				_on_line(seen, "the other role line's band", line.position.y, band.position.y)
				_on_line(seen, "the other role line's height", line.size.y, band.size.y)
				assert_int(other.role.vertical_alignment).is_equal(VERTICAL_ALIGNMENT_CENTER)
				for shown: Rect2 in WordBox.all_in(other.role):
					(
						assert_bool(line.encloses(shown))
						. override_failure_message("%s: %s" % [seen, shown])
						. is_true()
					)
				var rule: Vector4 = desk.card_rule
				var card: Rect2 = worn.card.get_global_rect()
				var inside: Rect2 = card.grow_individual(-rule.x, -rule.y, -rule.z, -rule.w)
				inside = inside.grow(-desk.placard_rule_clear + 0.01)
				var shadow: Rect2 = worn.placard.shadow_rect()
				(
					assert_float(shadow.position.x)
					. override_failure_message("%s: shadow %s" % [where, shadow])
					. is_greater_equal(board.position.x - 0.01)
				)
				(
					assert_bool(inside.encloses(shadow))
					. override_failure_message("%s: shadow %s in %s" % [where, shadow, inside])
					. is_true()
				)
				(
					assert_bool(worn.portrait_rect().intersects(board))
					. override_failure_message(seen)
					. is_false()
				)
