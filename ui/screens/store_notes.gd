class_name StoreNotes
extends RefCounted
## Builders for what hangs above a shop's shelf: the sign, the coupon booklet and the rail
## of slips (the black market's warning and Resentment count), plus the state store's
## notes on why its counter is short.

## Font size of the shop's notes at the standard text size.
const NOTE_SIZE: int = 20
## Gap in pixels between the Resentment name and its count.
const COUNT_GAP: int = 12
## Wear seed for the warning slip.
const WARNING: int = 3
## Wear seed for the Resentment slip.
const RESENTED: int = 9


## The black market's note on the Resentment each purchase adds.
static func warning(controller: RunController) -> Control:
	var note: KeywordText = KeywordText.new()
	note.add_theme_font_size_override("normal_font_size", TextSize.px(NOTE_SIZE))
	note.add_theme_color_override("default_color", ScreenKit.INK)
	# On one line, so its slip is as wide as its words.
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	var text: String = TranslationServer.translate("market.warning")
	note.set_rule(text.format({"rise": controller.figures.purchase_resentment()}))
	return RailSlip.new(note, WARNING)


## Notes explaining a short counter in the state store: rationing, then Short Supply,
## each only while it applies.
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


## Slip with the Resentment name followed by `count` (the label the screen animates), in red.
static func resentment_slip(count: Label) -> Control:
	count.add_theme_color_override("font_color", ScreenKit.RED)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	var named: Label = ScreenKit.eyebrow(TranslationServer.translate("keyword.resentment.name"))
	var trim: Vector2i = RoomKit.ROOM.count_trim
	count.add_theme_font_override("font", RoomKit.trimmed(CommonsTheme.BOLD, trim))
	return RailSlip.new(ScreenKit.row([named, count], COUNT_GAP), RESENTED)


## Text for an animated count: `value` rounded to a whole number.
static func whole(value: float) -> String:
	return str(roundi(value))


## Animates the Resentment count from `shown_count` to the run's value, pulsing on a rise.
## Writes "None reported" instead while the true figure is hidden. Returns the value shown.
static func count_resentment(count: Label, shown_count: float, state: RunView) -> float:
	if not ShownFigures.is_true(state, RunCorrections.RESENTMENT):
		count.text = ShownFigures.none_reported()
		return shown_count
	UiMotion.count(count, shown_count, state.resentment(), whole)
	if state.resentment() > shown_count:
		UiMotion.pulse(count)
	return state.resentment()


## The hanging sign with the shop's name (black market or state store).
static func sign_board(market: bool) -> Control:
	var room: StoreRoom = RoomKit.ROOM
	var title_key: String = "market.title" if market else "store.title"
	var title: Label = ScreenKit.styled(
		TranslationServer.translate(title_key), CommonsTheme.HEADLINE
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", ScreenKit.SEAL)
	title.add_theme_font_override("font", RoomKit.trimmed(CommonsTheme.BOLD, room.sign_trim))
	var sign_panel: PanelContainer = RoomKit.panel(
		RoomParts.SIGN, RoomShadow.Kind.HANGS, room.sign_inset
	)
	sign_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sign_panel.add_child(title)
	return sign_panel


## Coupons text as a shop shows it; reads as ample at the final corruption stage.
static func coupon_text(value: float) -> String:
	return ShownFigures.coupons(roundi(value), "store.coupons")


## Container for `rail` at the right of the booklet. In the black market, `notes` sit in a
## column above the rail. `head_row` sets the container's top margin.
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


## The head row: sign, booklet and rail, aligned on the sign's centre line. The booklet's
## cover and the rail's first line (`first`) are centred on the painted sign, but the
## top margins are limited so the booklet's true figures or a two-line rail never end below
## the sign's bottom. Room is reserved for two lines, so the rail does not move as it fills.
static func head_row(
	board: Control, booklet: CouponBooklet, rail: MarginContainer, first: Control
) -> Control:
	var booklet_holder: MarginContainer = MarginContainer.new()
	booklet_holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	booklet_holder.add_child(booklet)
	var align_parts: Callable = func() -> void:
		var middle: float = StoreNotes._painted_middle(board)
		var cover: Rect2 = ArtSilhouette.of(booklet.cover())
		var line_height: float = maxf(first.size.y, ReformStrip.TAG_HEIGHT + RoomKit.ROOM.slip_drop)
		var two_lines_height: float = line_height * 2.0 + ReformStrip.GAP.y
		# For each holder: the wanted top margin (x) and the height of what hangs below it (y).
		var tops: Dictionary[MarginContainer, Vector2] = {
			booklet_holder: Vector2(middle - cover.get_center().y, booklet.size.y),
			rail: Vector2(board.size.y / 2.0 - first.size.y / 2.0, two_lines_height),
		}
		for place: MarginContainer in tops:
			var low: float = maxf(board.size.y - tops[place].y, 0.0)
			place.add_theme_constant_override("margin_top", roundi(clampf(tops[place].x, 0.0, low)))
	for piece: Control in [board, booklet, booklet.cover(), first]:
		piece.resized.connect(align_parts)
	return ScreenKit.row([board, booklet_holder, rail], roundi(RoomKit.ROOM.header_split))


## Vertical centre of the sign's painted board, excluding its chains (see RoomBox.paint_in).
static func _painted_middle(board: Control) -> float:
	var paint: RoomBox = board.get_theme_stylebox("panel") as RoomBox
	if paint == null:
		return board.size.y / 2.0
	var drawn: Rect2 = Rect2(Vector2.ZERO, board.size)
	var top: float = paint.paint_in(drawn, SIDE_TOP, 0.0, drawn.size.x)
	var foot: float = drawn.size.y - paint.paint_in(drawn, SIDE_BOTTOM, 0.0, drawn.size.x)
	return (top + foot) / 2.0


## The black market's rail of slips: the warning and the Resentment count shown on
## `resentment`.
static func market_rail(controller: RunController, resentment: Label) -> Control:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", ReformStrip.GAP.x)
	row.add_theme_constant_override("v_separation", ReformStrip.GAP.y)
	row.add_child(warning(controller))
	row.add_child(resentment_slip(resentment))
	var rail: RoomBox = RoomBox.new(RoomParts.RAIL, RoomShadow.Kind.HANGS)
	# Draw a rail behind each line of slips; slips that do not fit move to a second line.
	var draw_rails: Callable = func() -> void:
		for line: Rect2 in ReformStrip.rail_lines(row):
			rail.draw(row.get_canvas_item(), line)
	row.draw.connect(draw_rails)
	return row
