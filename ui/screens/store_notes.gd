class_name StoreNotes
extends RefCounted
## What hangs over a shop's shelf (ADR 0044): its sign, the coupon booklet, and the slips
## its rail holds before the Reforms in force. The black market's are the Resentment it
## has counted and the warning of what every purchase there costs beyond coupons; the
## state store's say why its counter is short while rationing or Short Supply holds.

## The font size of the notes a shop prints, at Standard.
const NOTE_SIZE: int = 20
## The least width of the warning at the right of the black market's heading.
const NOTE_WIDTH: float = 860.0
## Between the Resentment's name and its count, in pixels.
const COUNT_GAP: int = 12
## The seed of the wear on the warning's slip.
const WARNING: int = 3
## The seed of the wear on the rationing note's slip.
const RATIONED: int = 5
## The seed of the wear on the Short Supply note's slip.
const SHORT: int = 7
## The seed of the wear on the Resentment's slip.
const RESENTED: int = 9


## The black market's note of what each purchase there costs beyond coupons, in Resentment.
static func warning(controller: RunController) -> Control:
	var note: KeywordText = KeywordText.new()
	note.add_theme_font_size_override("normal_font_size", TextSize.px(NOTE_SIZE))
	note.add_theme_color_override("default_color", ScreenKit.INK)
	note.custom_minimum_size = Vector2(NOTE_WIDTH, 0)
	var text: String = TranslationServer.translate("market.warning")
	note.set_rule(text.format({"rise": controller.figures.purchase_resentment()}))
	return RailSlip.new(note, WARNING)


## The state store's note, in red on one line, of why its counter is short while rationing holds.
static func rationing(controller: RunController) -> Control:
	var slots: int = controller.store.store_stock().size()
	var text: String = Strings.count("store.rationed", slots).format(
		{"below": controller.figures.rationing_lifts_below()}
	)
	return _red(text, RATIONED)


## The state store's note of the Cadres Short Supply keeps off its counter (ADR 0023).
static func short_supply(controller: RunController) -> Control:
	return _red(Strings.count("store.short_supply", controller.store.short_supply()), SHORT)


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


## The page's eyebrow and title, the black market's or the state store's, lettered on the
## sign that hangs from the beam.
static func sign_board(market: bool) -> Control:
	var room: StoreRoom = RoomKit.ROOM
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	var eyebrow: String = "market.eyebrow" if market else "store.eyebrow"
	lines.add_child(ScreenKit.eyebrow(TranslationServer.translate(eyebrow)))
	var title_key: String = "market.title" if market else "store.title"
	var title: Label = ScreenKit.styled(
		TranslationServer.translate(title_key), CommonsTheme.HEADLINE
	)
	title.add_theme_color_override("font_color", ScreenKit.SEAL)
	title.add_theme_font_override("font", RoomKit.trimmed(CommonsTheme.BOLD, room.sign_trim))
	lines.add_child(title)
	var made: PanelContainer = RoomKit.panel(RoomParts.SIGN, RoomShadow.Kind.HANGS, room.sign_inset)
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	made.add_child(lines)
	return made


## Coupons as a shop shows them: ample at the stage past the last (ADR 0022).
static func coupon_text(value: float) -> String:
	return ShownFigures.coupons(roundi(value), "store.coupons")


## The rail's own place on the wall, at the right of the booklet: its first line is at one
## height whatever hangs from it, and what does not fit hangs from a line below. The state
## store's is as low as the text size leaves room for two.
static func rail_place(rail: ReformStrip, market: bool) -> Control:
	var drop: Vector2 = RoomKit.ROOM.rail_drop
	var sizes: Array[float] = TextSize.PARAMS.text_scales
	var grown: float = inverse_lerp(sizes[0], sizes[-1], TextSize.factor())
	var place: MarginContainer = MarginContainer.new()
	var top: float = 0.0 if market else lerpf(drop.x, drop.y, grown)
	place.add_theme_constant_override("margin_top", roundi(top))
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	place.add_child(rail)
	return place


## Clips the shop's slips to its rail: the black market's Resentment, counted on
## resentment, and its warning; or the state store's notes while they hold.
static func clip_to(
	strip: ReformStrip, controller: RunController, resentment: Label = null
) -> void:
	if resentment != null:
		strip.add_note(warning(controller))
		strip.add_note(resentment_slip(resentment))
		return
	if controller.figures.is_rationed():
		strip.add_note(rationing(controller))
	if controller.store.short_supply() > 0:
		strip.add_note(short_supply(controller))


## One line of red on a slip.
static func _red(text: String, which: int) -> Control:
	var note: Label = ScreenKit.label(text, NOTE_SIZE)
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	note.add_theme_color_override("font_color", ScreenKit.RED)
	return RailSlip.new(note, which)
