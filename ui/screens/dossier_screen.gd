class_name DossierScreen
extends Control
## Page listing what the player has observed of each villager this run: bids, calls, bombs,
## passes, plays over a teammate, first-out finishes, landlord rounds, any seen trait shift
## and the marks on the villager's card. It never names a personality.

## Each line's string key and the observation it reports.
const LINES: Dictionary[String, Observations.Kind] = {
	"dossier.bombs": Observations.Kind.BOMBS,
	"dossier.passes": Observations.Kind.PASSES,
	"dossier.beat_teammate": Observations.Kind.BEAT_TEAMMATE,
	"dossier.went_out": Observations.Kind.WENT_OUT,
	"dossier.landlord": Observations.Kind.LANDLORD_ROUNDS,
}
## Size of a villager's portrait, in pixels.
const PORTRAIT_SIZE: Vector2 = Vector2(150, 188)
## Font size of a villager's lines at the standard text size.
const LINE_SIZE: int = 22

var _entries: Dictionary[int, PackedStringArray] = {}

var _app: App


## Builds the page for `app`: a card for each villager still in the village.
func open(app: App) -> void:
	_app = app
	var state: RunView = app.controller.run
	var column: VBoxContainer = SheetPad.over_board(self, SheetPad.BOARD_WIDTH)
	column.add_child(ScreenKit.header(tr("dossier.eyebrow"), tr("dossier.title")))
	var cards: Array[Control] = []
	for seat: int in range(1, Seats.COUNT):
		# A family gone from the village is not shown again this run.
		if not app.controller.seats.seat_gone(seat):
			cards.append(_villager(app, state, seat))
	column.add_child(ScreenKit.row(cards, 28))
	var back: Button = ScreenKit.button(tr("dossier.back"), CommonsTheme.PRIMARY)
	back.pressed.connect(app.back)
	column.add_child(back)
	ScreenKit.reveal(column)
	back.grab_focus()


## Goes back on cancel (Escape or gamepad B), like the Back button.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenKit.take_cancel(self, event):
		_app.back()


## The lines shown for `seat`, for tests.
func entries(seat: int) -> PackedStringArray:
	return _entries.get(seat, PackedStringArray())


func _villager(app: App, state: RunView, seat: int) -> Control:
	var sheet: VBoxContainer = ScreenKit.card(Vector2(420, 0))
	var portrait: TextureRect = TextureRect.new()
	portrait.texture = app.seat_portrait(seat, PORTRAIT_SIZE)
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet.add_child(portrait)
	sheet.add_child(
		ScreenKit.styled(app.controller.seats.seated_full_name(seat), CommonsTheme.TITLE)
	)
	var lines: PackedStringArray = _lines(state.observations(), state.table()[seat])
	# A trait that changes with a meter is listed only once it has been seen at work.
	var trait_shift: String = app.controller.seats.shift_line(seat)
	if not trait_shift.is_empty():
		lines.append(trait_shift)
	# The marks on the household's card.
	for key: String in app.controller.seats.mark_keys(seat):
		lines.append(tr(key))
	_entries[seat] = lines
	for text: String in lines:
		sheet.add_child(ScreenKit.label(text, LINE_SIZE))
	return ScreenKit.card_panel(sheet)


func _lines(seen: Observations, family: String) -> PackedStringArray:
	if not seen.has_family(family):
		return PackedStringArray([tr("dossier.empty")])
	var lines: PackedStringArray = []
	var bids: int = seen.count(family, Observations.Kind.BIDS)
	var called: int = seen.count(family, Observations.Kind.CALLS)
	lines.append(tr("dossier.calls").format({"called": called, "bids": bids}))
	for key: String in LINES:
		lines.append(tr(key).format({"count": seen.count(family, LINES[key])}))
	return lines
