class_name StoreNotes
extends RefCounted
## What hangs over a shop's shelf (ADR 0044): its sign, the coupon booklet, and the slips
## the black market's rail holds before the Reforms in force, the Resentment it has counted
## and the warning of what every purchase there costs beyond coupons. Also the state
## store's notes of why its counter is short while rationing or Short Supply holds, which
## hang where the Cadres are missing (EmptyPlace).

## The font size of the notes a shop prints, at Standard.
const NOTE_SIZE: int = 20
## Between the Resentment's name and its count, in pixels.
const COUNT_GAP: int = 12
## The seed of the wear on the warning's slip.
const WARNING: int = 3
## The seed of the wear on the Resentment's slip.
const RESENTED: int = 9


## The black market's note of what each purchase there costs beyond coupons, in Resentment.
static func warning(controller: RunController) -> Control:
	var note: KeywordText = KeywordText.new()
	note.add_theme_font_size_override("normal_font_size", TextSize.px(NOTE_SIZE))
	note.add_theme_color_override("default_color", ScreenKit.INK)
	# On one line, so its slip is as wide as its words.
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	var text: String = TranslationServer.translate("market.warning")
	note.set_rule(text.format({"rise": controller.figures.purchase_resentment()}))
	return RailSlip.new(note, WARNING)


## The state store's notes of why its counter is short: rationing's, then Short Supply's
## (ADR 0023), each while it holds.
static func shortages(controller: RunController) -> Array[String]:
	var notes: Array[String] = []
	if controller.figures.is_rationed():
		var slots: int = controller.store.store_stock().size()
		notes.append(
			Strings.count("store.rationed", slots).format(
				{"below": controller.figures.rationing_lifts_below()}
			)
		)
	if controller.store.short_supply() > 0:
		notes.append(Strings.count("store.short_supply", controller.store.short_supply()))
	return notes


## The black market's Resentment count on a slip after its name, in red: count is the
## label the screen rolls.
static func resentment_slip(count: Label) -> Control:
	count.add_theme_color_override("font_color", ScreenKit.RED)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	var named: Label = ScreenKit.eyebrow(TranslationServer.translate("keyword.resentment.name"))
	var trim: Vector2i = RoomKit.ROOM.count_trim
	count.add_theme_font_override("font", RoomKit.trimmed(CommonsTheme.BOLD, trim))
	return RailSlip.new(ScreenKit.row([named, count], COUNT_GAP), RESENTED)


## A rolling count's text: the nearest whole number.
static func whole(value: float) -> String:
	return str(roundi(value))


## Rolls the black market's Resentment count from shown to the run's, pulsing as it
## rises, or writes "None reported" while it is not shown as it is, with no pulse (ADR
## 0022). Returns the value the count now shows.
static func count_resentment(count: Label, shown: float, state: RunView) -> float:
	if not ShownFigures.is_true(state, RunCorrections.RESENTMENT):
		count.text = ShownFigures.none_reported()
		return shown
	UiMotion.count(count, shown, state.resentment(), whole)
	if state.resentment() > shown:
		UiMotion.pulse(count)
	return state.resentment()


## The page's name, the black market's or the state store's, lettered in the middle of the
## sign that hangs from the beam.
static func sign_board(market: bool) -> Control:
	var room: StoreRoom = RoomKit.ROOM
	var title_key: String = "market.title" if market else "store.title"
	var title: Label = ScreenKit.styled(
		TranslationServer.translate(title_key), CommonsTheme.HEADLINE
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ScreenKit.SEAL)
	title.add_theme_font_override("font", RoomKit.trimmed(CommonsTheme.BOLD, room.sign_trim))
	var made: PanelContainer = RoomKit.panel(RoomParts.SIGN, RoomShadow.Kind.HANGS, room.sign_inset)
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	made.add_child(title)
	return made


## Coupons as a shop shows them: ample at the stage past the last (ADR 0022).
static func coupon_text(value: float) -> String:
	return ShownFigures.coupons(roundi(value), "store.coupons")


## The rail's own place on the wall, at the right of the booklet: its first line is at one
## height whatever hangs from it, and what does not fit hangs from a line below. The black
## market's notes hang on a rail of their own over it, so its head starts the line its
## slips hang on. hang_on_sign sets how far down the first line hangs.
static func rail_place(rail: ReformStrip, notes: Control = null) -> MarginContainer:
	var place: MarginContainer = MarginContainer.new()
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if notes == null:
		place.add_child(rail)
		return place
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", ReformStrip.GAP.y)
	column.add_child(notes)
	column.add_child(rail)
	place.add_child(column)
	return place


## The head row: the sign, the booklet and the rail's place on one centre line. The sign
## hangs by its chains from the top and is the tallest of the three, so the booklet's
## cover comes to the middle of the sign's painted board by its own paint, and the rail's
## first line (first, the piece at the top of rail's place) to the sign's middle, unless
## what hangs under them would then end below the sign's foot: the booklet's true figures,
## or a rail of two lines, which the first line keeps room for whether it holds one line or
## two, so it never moves with what is held.
static func head_row(
	board: Control, booklet: CouponBooklet, rail: MarginContainer, first: Control
) -> Control:
	var hung: MarginContainer = MarginContainer.new()
	hung.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hung.add_child(booklet)
	var hang: Callable = func() -> void:
		var middle: float = StoreNotes._painted_middle(board)
		var cover: Rect2 = ArtSilhouette.of(booklet.cover())
		var line: float = maxf(first.size.y, ReformStrip.TAG_HEIGHT + RoomKit.ROOM.slip_drop)
		var lines: float = line * 2.0 + ReformStrip.GAP.y
		var tops: Dictionary[MarginContainer, Vector2] = {
			hung: Vector2(middle - cover.get_center().y, booklet.size.y),
			rail: Vector2(board.size.y / 2.0 - first.size.y / 2.0, lines),
		}
		for place: MarginContainer in tops:
			var low: float = maxf(board.size.y - tops[place].y, 0.0)
			place.add_theme_constant_override("margin_top", roundi(clampf(tops[place].x, 0.0, low)))
	for piece: Control in [board, booklet, booklet.cover(), first]:
		piece.resized.connect(hang)
	return ScreenKit.row([board, hung, rail], roundi(RoomKit.ROOM.header_split))


## The middle down of a sign's painted board, its chains left out (RoomBox.paint_in).
static func _painted_middle(board: Control) -> float:
	var paint: RoomBox = board.get_theme_stylebox("panel") as RoomBox
	if paint == null:
		return board.size.y / 2.0
	var drawn: Rect2 = Rect2(Vector2.ZERO, board.size)
	var top: float = paint.paint_in(drawn, SIDE_TOP, 0.0, drawn.size.x)
	var foot: float = drawn.size.y - paint.paint_in(drawn, SIDE_BOTTOM, 0.0, drawn.size.x)
	return (top + foot) / 2.0


## The black market's slips on a rail of their own: its warning, and its Resentment,
## counted on resentment.
static func market_rail(controller: RunController, resentment: Label) -> Control:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", ReformStrip.GAP.x)
	row.add_theme_constant_override("v_separation", ReformStrip.GAP.y)
	row.add_child(warning(controller))
	row.add_child(resentment_slip(resentment))
	var rail: RoomBox = RoomBox.new(RoomParts.RAIL, RoomShadow.Kind.HANGS)
	# A rail behind each line of slips: what does not fit the first hangs from a second.
	var drawn: Callable = func() -> void:
		for line: Rect2 in ReformStrip.rail_lines(row):
			rail.draw(row.get_canvas_item(), line)
	row.draw.connect(drawn)
	return row
