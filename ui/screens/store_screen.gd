class_name StoreScreen
extends Control
## A shop between Sets, built as a room (ADR 0044): Cadres on the back shelf, bought with
## coupons, a reroll, and what you already hold, pinned on a board. With market set it is
## the black market behind the state store: the room goes dark, prices are higher, the plot
## can be enlarged, and every purchase adds Resentment, which the rail counts. Every
## purchase and every sale of a held Cadre or Campaign (SellDesk, ADR 0040) goes through
## the run controller. The page fits one 1920x1080 screen in four rows (RoomColumn): the
## sign, the coupon booklet and the rail (StoreNotes); the Cadres (CadreCounter) beside the
## Directives or the plot's cards; the shelf's cubbyholes and the door (StoreShelf); and
## your board beside "On the counter" (StoreCounter), whose papers show their rules in one
## shared DetailSlip. Each piece is a stall set up with the page's StallContext; a bought
## envelope opens over the page. The page is left by the door or the curtain (RoomLeaving).

## Modifier names are long, so they print a step below the title size (the set intro's
## debuff card uses it).
const NAME_SIZE: int = 32
## The black market is the store after dark, sealed in black ink.
const NIGHT: Color = Color(0.36, 0.34, 0.46)
## The dark laid over the black market's backdrop.
const NIGHT_SHADE: Color = Color(0.03, 0.02, 0.09, 0.3)
## A framed Cadre on the shelf, the same in both shops.
const CARD: Vector2 = Vector2(360, 470)
## The gap, in pixels, between the Cadres and the side beside them.
const MAIN_GAP: int = 12
## The most room the Cadre board takes; its cards shrink to fit six.
const BOARD_BOX: Vector2 = Vector2(612, 122)

## True for the black market. Set on the scene.
@export var market: bool = false

## The Cadres on the shelf, with the seal pressed on one bought and the rank it asks.
var cadres: CadreCounter = CadreCounter.new()
## The coupons the player holds, on the booklet's cover.
var coupons: Label = ScreenKit.styled("", CommonsTheme.TITLE)
## The player's Cadres, pinned on the board on the counter.
var board: NoticeBoard = NoticeBoard.new()
## The black market's Resentment count; the state store has none.
var resentment: Label = null
## The black market's plot cards and upgrades; the state store has none.
var goods: MarketGoods = null
## The back shelf's cubbyholes and the door.
var shelf: StoreShelf
## The state store's Directives beside its Cadres; the black market has none.
var directives: DirectiveRow = null
## The state store's cards for the communal deck (ADR 0042); the black market has none.
var deck_goods: DeckGoods = null
## The Campaign on the counter, and the tray of those held.
var campaign_stall: CampaignStall = CampaignStall.new()
## The Reform on the counter, and the rail of those in force.
var reform_stall: ReformStall = ReformStall.new()
## Explains what is hovered or focused on the counter, the board and the rail.
var slip: DetailSlip = DetailSlip.new()
## The envelope on the counter, and the envelope opened over the page (ADR 0021).
var envelope_stall: EnvelopeStall = EnvelopeStall.new()
## Sells back the held Cadres and Campaigns (ADR 0040).
var sale: SellDesk = SellDesk.new()
## The whole deck and the plot, with their marks (ADR 0041).
var deck: DeckSheet = DeckSheet.new()
## The desk that marks a deck card (ADR 0041), an ink pad on the shelf.
var desk_stall: DeskStall
## The household's true figures, shown only at the stage past the last (ADR 0022).
var books: SmallLedger = SmallLedger.new(2)
var _app: App
## What every stall on the page is set up with.
var _shop: StallContext
var _column: RoomColumn = RoomColumn.new()
var _booklet: CouponBooklet
var _shown_resentment: float = 0.0
## True once the page is being left, which happens once.
var _leaving: bool = false
## The page's main blocks by name, for the layout test.
var _blocks: Dictionary[String, Control] = {}


## Cancel (Escape, or B on a pad) goes back from the black market, as Back does.
func _unhandled_input(event: InputEvent) -> void:
	if market and ScreenKit.take_cancel(self, event):
		_back()


## Builds the page for app's run; call once when the screen is served.
func open(app: App) -> void:
	_app = app
	slip.quiet = app.arrival.is_running
	_shop = StallContext.new(app, market, slip, deck, is_issuing)
	_build_room()
	_set_up_stalls()
	_column.add_child(_header_row())
	_column.add_child(_main_row())
	_column.add_child(_shelf_row())
	_column.add_child(_counter_row())
	add_child(cadres.seal)
	add_child(cadres.picker)
	add_child(slip)
	add_child(deck)
	deck.setup(app.controller)
	deck.closed.connect(_on_deck_closed)
	deck.chosen.connect(_on_chosen)
	desk_stall.setup(_shop)
	_shown_resentment = app.controller.run.resentment()
	refresh()
	ScreenKit.reveal(_column)
	ScarceStamp.press_under(cadres.row, UiMotion.PRESETS.scarce_wait)
	shelf.door.grab_focus()
	# An envelope left open, as by a save taken while choosing, is shown open again.
	envelope_stall.resume()


## The page's main blocks by name, each a rectangle that must fit the screen without
## overlapping another: heading, notes, counter, side, buttons, door, board and shelf.
func blocks() -> Dictionary[String, Control]:
	return _blocks.duplicate()


## What the arrival points at here (ADR 0026): the first Cadre, the curtain, a plot card.
func tutorial_target(key: String) -> Control:
	match key:
		"buy":
			return cadres.first_card()
		"door":
			return shelf.curtain
		"plot_card":
			return null if goods == null else goods.card_button(0)
	return null


## What the arrival's slip keeps clear of here: the cubbyholes, the door's notice and
## your board with its Campaigns, so a slip by the plot's card never stands over the way
## on, the Deck button or a heading on the cork.
func tutorial_avoid() -> Array[Rect2]:
	var own: Rect2 = _blocks["board"].get_global_rect()
	return [shelf.row.get_global_rect(), shelf.door.notice_on_screen(), own]


## Where the arrival's way on stands here: on the counter, between the board and what is
## for sale.
func tutorial_begin(extent: Vector2) -> Vector2:
	var left: float = _blocks["board"].get_global_rect().end.x
	var right: float = _blocks["shelf"].get_global_rect().position.x
	var foot: float = _blocks["board"].get_global_rect().end.y
	return Vector2((left + right - extent.x) / 2.0, foot - extent.y)


## True while any purchase, issue or enactment is being acted out, a rank is asked, or the
## page is being left.
func is_issuing() -> bool:
	var directing: bool = directives != null and directives.is_busy()
	var stalls: bool = campaign_stall.is_busy() or reform_stall.is_busy()
	stalls = stalls or envelope_stall.is_busy() or cadres.is_busy()
	return stalls or directing or deck.is_open() or _leaving


## Shows the run as it is now: the coupons, every stall's offers and the board. What had
## the focus may be made again, so the door takes it when nothing has it.
func refresh() -> void:
	var controller: RunController = _app.controller
	var state: RunView = controller.run
	_booklet.show_held(state.coupons())
	cadres.show_stock()
	shelf.reroll.text = tr("store.reroll").format({"price": _shop.desk.reroll_price()})
	shelf.reroll.disabled = not _shop.desk.can_reroll()
	books.show_shop(state)
	if market:
		_shown_resentment = StoreNotes.count_resentment(resentment, _shown_resentment, state)
		goods.refresh()
	else:
		directives.show_offers()
		deck_goods.refresh()
	board.show_cadres(controller)
	campaign_stall.show_offer()
	reform_stall.show_offer()
	envelope_stall.show_offer()
	desk_stall.show_offer()
	sale.refresh()
	if get_viewport().gui_get_focus_owner() == null:
		shelf.door.grab_focus()


## The painted room, dark in the black market, and the rows that stand in it.
func _build_room() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(RoomBackdrop.new(ScreenKit.ART.store, NIGHT if market else Color.WHITE))
	if market:
		add_child(ScreenKit.shade(NIGHT_SHADE))
		_column.modulate = RoomKit.ROOM.night
	add_child(_column)
	_column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The stalls every shop has, each reporting back to the page.
func _set_up_stalls() -> void:
	desk_stall = DeskStall.new(market)
	cadres.setup(_shop, board, self)
	cadres.paid.connect(_roll_coupons)
	cadres.settled.connect(_on_cadre_settled)
	campaign_stall.setup(_shop)
	campaign_stall.spent.connect(_on_spent)
	reform_stall.setup(_shop)
	reform_stall.spent.connect(_on_spent)
	envelope_stall.setup(_shop, self)
	envelope_stall.spent.connect(_on_spent)
	envelope_stall.settled.connect(_on_envelope_settled)
	board.pinned = true
	board.setup(_shop.controller.figures.cadre_slots(), BOARD_BOX)
	board.empty_line = tr("store.shelf.empty")
	sale.setup(_shop, board, campaign_stall.tray)
	sale.sold.connect(_on_sold)


func _header_row() -> Control:
	var heading: Control = StoreNotes.sign_board(market)
	_booklet = CouponBooklet.new(coupons, books)
	if market:
		resentment = ScreenKit.styled("", CommonsTheme.TITLE)
	var rail: ReformStrip = reform_stall.strip
	var notes: Control = StoreNotes.market_rail(_app.controller, resentment) if market else null
	_blocks.merge({"heading": heading, "coupons": _booklet, "notes": rail})
	var first: Control = notes.get_child(0) if market else rail.plate()
	return StoreNotes.head_row(heading, _booklet, StoreNotes.rail_place(rail, notes), first)


func _main_row() -> Control:
	var side: Control
	if market:
		goods = MarketGoods.new()
		goods.setup(_shop)
		goods.spent.connect(refresh)
		# The black market's cubbyholes are full with its upgrades, so its ink pad stands
		# on the shelf under the plot stall.
		side = VBoxContainer.new()
		side.add_child(goods.panel())
		desk_stall.ticket.set_thing_tall(RoomKit.ROOM.shelf_thing)
		desk_stall.ticket.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		side.add_child(desk_stall.ticket)
	else:
		directives = DirectiveRow.new()
		directives.setup(_shop)
		directives.spent.connect(_on_spent)
		directives.settled.connect(refresh)
		directives.fit_beside(cadres.row, MAIN_GAP, _column)
		side = directives
	# What hangs on the wall keeps room over it for its clip.
	var hung: MarginContainer = MarginContainer.new()
	hung.add_theme_constant_override("margin_top", roundi(RoomKit.ROOM.clip_rise))
	hung.add_child(side)
	if not market:
		side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cadres.row.size_flags_vertical = Control.SIZE_SHRINK_END
	_blocks.merge({"counter": cadres.row, "side": side})
	return ScreenKit.row([cadres.row, hung], MAIN_GAP)


## The cubbyholes and the door.
func _shelf_row() -> Control:
	shelf = StoreShelf.new(market)
	shelf.wants.connect(_column.want_holes)
	shelf.reroll.pressed.connect(_on_reroll)
	slip.follow(shelf.deck, "", tr("deck.open_tip"))
	shelf.deck.pressed.connect(_open_deck)
	if market:
		shelf.door.pressed.connect(_back)
		shelf.add_upgrades(goods)
	else:
		shelf.door.pressed.connect(_leave)
		shelf.curtain.pressed.connect(_to_market)
		deck_goods = DeckGoods.new()
		deck_goods.setup(_shop)
		shelf.add_stalls(desk_stall.ticket, deck_goods.strip)
	_blocks.merge({"buttons": shelf.row, "door": shelf.door})
	return shelf


## Your board on the left, and what is on the counter on the right.
func _counter_row() -> Control:
	var counter: StoreCounter = StoreCounter.new(board, campaign_stall.tray, _offers())
	_blocks.merge({"board": counter.own, "shelf": counter.shelf})
	return counter


## The offers "On the counter": the Campaign's, the Reform's and the envelope's.
func _offers() -> Array[Control]:
	return [campaign_stall.offers, reform_stall.offers, envelope_stall.offers]


## A Cadre's purchase is over: the page shows the run, and the card's place on the board
## swells once the card has flown there.
func _on_cadre_settled(slot: int) -> void:
	refresh()
	if slot >= 0:
		board.pulse_slot(slot)


## The coupons roll to what the run holds now, and the count swells.
func _roll_coupons() -> void:
	_booklet.show_held(_app.controller.run.coupons())
	UiMotion.pulse(coupons)


## Coupons were paid elsewhere on the page: they roll down while the purchase plays.
func _on_spent() -> void:
	_roll_coupons()
	shelf.reroll.disabled = not _shop.desk.can_reroll()
	books.show_shop(_app.controller.run)


## Something held was sold back: the coupons count up, and the freed place swells.
func _on_sold(campaign: bool) -> void:
	refresh()
	UiMotion.pulse(coupons)
	if not campaign:
		board.pulse_slot(_app.controller.run.held_cadres().size())


func _on_reroll() -> void:
	# A reroll frees the counter's cards, so it waits for a purchase being acted out.
	if is_issuing() or not _app.arrival.attempt("reroll"):
		return
	if market:
		_app.controller.market_reroll()
	else:
		_app.controller.reroll()
	slip.hide_slip()
	refresh()
	var offered: Array[Control] = _offers()
	if directives != null:
		offered.append(directives)
	var fresh: Array[Control] = []
	fresh.assign(cadres.row.get_children())
	for offers: Control in offered:
		for paper: Node in offers.find_children("*", "PanelContainer", false, false):
			fresh.append(paper as Control)
	UiMotion.enter(fresh)
	ScarceStamp.press_under(cadres.row, UiMotion.PRESETS.scarce_wait)


## The deck sheet, read-only, over the page.
func _open_deck() -> void:
	if not is_issuing():
		slip.hide_slip()
		deck.open_deck()


## Back to the page's first button, unless the sheet stood over an open envelope, which
## takes the focus back itself.
func _on_deck_closed() -> void:
	if not envelope_stall.is_busy():
		shelf.door.grab_focus()


## The desk marked a card, or a card came into the deck: the coupons count down and the
## paper says it is done.
func _on_chosen(_card_id: int) -> void:
	# A deck card kept from an envelope sounds as the envelope acts it out.
	if not envelope_stall.is_busy():
		Audio.play(AudioEvents.STORE_BUY)
	refresh()
	UiMotion.pulse(coupons)


## An envelope was answered: the page shows what it gave, wherever that went.
func _on_envelope_settled() -> void:
	refresh()
	shelf.door.grab_focus()


## Back to the state store, through the door, once nothing is being acted out or chosen.
func _back() -> void:
	if not is_issuing() and _app.arrival.attempt("back"):
		_go(shelf.door.way_out(), RoomLeaving.light(), func() -> void: _app.back())


## Through the curtain to the black market, once nothing is being acted out or chosen.
func _to_market() -> void:
	if is_issuing() or not _app.arrival.attempt("door"):
		return
	var dark: Color = RoomKit.ROOM.curtain_dark
	var serve: Callable = func() -> void: _app.show_screen(ScreenId.BLACK_MARKET, false, dark)
	_go(shelf.curtain.get_global_rect().get_center(), dark, serve)


## Leaves the store by the door for the next Quota, once nothing is being acted out or
## chosen. The run leaves on the press; the page follows.
func _leave() -> void:
	if is_issuing() or not _app.arrival.attempt("leave"):
		return
	_app.controller.leave_store()
	var light: Color = RoomLeaving.light()
	var serve: Callable = func() -> void: _app.show_screen(ScreenId.SET_INTRO, true, light)
	_go(shelf.door.way_out(), light, serve)


## Leaves the page through a point of it, once.
func _go(through: Vector2, into: Color, serve: Callable) -> void:
	_leaving = true
	slip.hide_slip()
	RoomLeaving.go(self, through, into, serve)
