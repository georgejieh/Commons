class_name StoreScreen
extends Control
## A shop between Sets, drawn as a room: Cadres on the back shelf, a reroll and the player's
## holdings. With `market` set it is the black market: pricier, with an enlargeable plot, and
## each purchase adds Resentment. Purchases go through the run controller.

## Font size for modifier names, a step below the title size; the set intro's debuff card
## also uses it.
const NAME_SIZE: int = 32
## Tint of the black market's backdrop and room.
const NIGHT: Color = Color(0.36, 0.34, 0.46)
## Dark overlay on the black market's backdrop.
const NIGHT_SHADE: Color = Color(0.03, 0.02, 0.09, 0.3)
## Size of a framed Cadre on the shelf; the same in both shops.
const CARD: Vector2 = Vector2(360, 470)
## Gap in pixels between the Cadres and the side block next to them.
const MAIN_GAP: int = 12
## Maximum size of the Cadre board; its cards shrink to fit six.
const BOARD_BOX: Vector2 = Vector2(612, 122)

## True for the black market. Set on the scene.
@export var market: bool = false

## The Cadres on the shelf, with the seal pressed on a bought one and the rank picker.
var cadres: CadreCounter = CadreCounter.new()
## Label with the player's coupons, on the booklet's cover.
var coupons: Label = ScreenKit.styled("", CommonsTheme.TITLE)
## The player's Cadres, pinned on the counter's board.
var board: NoticeBoard = NoticeBoard.new()
## The black market's Resentment count; the state store has none.
var resentment: Label = null
## The black market's plot cards and upgrades; null in the state store.
var goods: MarketGoods = null
## The back shelf's cubbyholes and the door.
var shelf: StoreShelf
## The state store's Directives beside its Cadres; null in the black market.
var directives: DirectiveRow = null
## The state store's cards for the communal deck; null in the black market.
var deck_goods: DeckGoods = null
## The Campaign on the counter and the tray of held Campaigns.
var campaign_stall: CampaignStall = CampaignStall.new()
## The Reform on the counter and the rail of Reforms in force.
var reform_stall: ReformStall = ReformStall.new()
## Slip explaining whatever is hovered or focused on the counter, board and rail.
var slip: DetailSlip = DetailSlip.new()
## The envelope on the counter and the envelope opened over the page.
var envelope_stall: EnvelopeStall = EnvelopeStall.new()
## Handles selling back held Cadres and Campaigns.
var sale: SellDesk = SellDesk.new()
## Sheet showing the whole deck and the plot, with their marks.
var deck: DeckSheet = DeckSheet.new()
## The desk that marks a deck card; an ink pad on the shelf.
var desk_stall: DeskStall
## The household's true figures; shown only at the final corruption stage.
var books: SmallLedger = SmallLedger.new(2)
var _app: App
## Shared setup for every stall on the page.
var _shop: StallContext
var _column: RoomColumn = RoomColumn.new()
var _booklet: CouponBooklet
var _shown_resentment: float = 0.0
## True once the page is being left (happens once).
var _leaving: bool = false
## The page's main blocks by name, for layout tests.
var _blocks: Dictionary[String, Control] = {}


func _unhandled_input(event: InputEvent) -> void:
	if market and ScreenKit.take_cancel(self, event):
		_back()


## Builds the page for `app`'s run; call once.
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
	# Reopens an envelope that was open when the run was saved.
	envelope_stall.resume()


## The page's main blocks by name (heading, coupons, notes, counter, side, buttons, door,
## board, shelf); each must fit the screen without overlapping another.
func blocks() -> Dictionary[String, Control]:
	return _blocks.duplicate()


## The control the tutorial points at for `key`: the first Cadre, the curtain or a plot card.
func tutorial_target(key: String) -> Control:
	match key:
		"buy":
			return cadres.first_card()
		"door":
			return shelf.curtain
		"plot_card":
			return null if goods == null else goods.card_button(0)
	return null


## Rects the tutorial's slip must avoid (see StoreTutorial).
func tutorial_avoid() -> Array[Rect2]:
	return StoreTutorial.kept(self)


## Rect for the tutorial's Skip plate of size `extent`; the rails are cut short of it
## (see StoreTutorial).
func tutorial_skip(extent: Vector2) -> Rect2:
	return StoreTutorial.skip_corner(self, extent)


## Position for the tutorial's way-on button of size `extent`: on the counter, between the
## board and the items for sale.
func tutorial_begin(extent: Vector2) -> Vector2:
	var board_right: float = _blocks["board"].get_global_rect().end.x
	var shelf_left: float = _blocks["shelf"].get_global_rect().position.x
	var board_bottom: float = _blocks["board"].get_global_rect().end.y
	return Vector2((board_right + shelf_left - extent.x) / 2.0, board_bottom - extent.y)


## True while a purchase, issue or enactment is animating, a rank is being asked, the deck
## sheet is open or the page is being left.
func is_issuing() -> bool:
	var directing: bool = directives != null and directives.is_busy()
	var stalls: bool = campaign_stall.is_busy() or reform_stall.is_busy()
	stalls = stalls or envelope_stall.is_busy() or cadres.is_busy()
	return stalls or directing or deck.is_open() or _leaving


## Updates the page to the run's current state: coupons, every stall's offers and the board.
## The door takes focus if nothing has it.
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


## Builds the painted room (dark in the black market) and adds the row column.
func _build_room() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(RoomBackdrop.new(ScreenKit.ART.store, NIGHT if market else Color.WHITE))
	if market:
		add_child(ScreenKit.shade(NIGHT_SHADE))
		_column.modulate = RoomKit.ROOM.night
	add_child(_column)
	_column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Sets up the stalls every shop has and connects their signals to the page.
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
		# The black market's cubbyholes hold its upgrades, so its ink pad goes under the plot
		# stall.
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
	# Leave room above the side block for its clip.
	var side_holder: MarginContainer = MarginContainer.new()
	side_holder.add_theme_constant_override("margin_top", roundi(RoomKit.ROOM.clip_rise))
	side_holder.add_child(side)
	if not market:
		side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cadres.row.size_flags_vertical = Control.SIZE_SHRINK_END
	_blocks.merge({"counter": cadres.row, "side": side})
	return ScreenKit.row([cadres.row, side_holder], MAIN_GAP)


## Builds the shelf row with the cubbyholes and the door.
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


## Builds the counter row: the board on the left, the items for sale on the right.
func _counter_row() -> Control:
	var counter: StoreCounter = StoreCounter.new(board, campaign_stall.tray, _offers())
	_blocks.merge({"board": counter.own, "shelf": counter.shelf})
	return counter


## The offers on the counter: the Campaign's, the Reform's and the envelope's.
func _offers() -> Array[Control]:
	return [campaign_stall.offers, reform_stall.offers, envelope_stall.offers]


## Called when a Cadre purchase finishes: refreshes the page and pulses the card's slot on
## the board.
func _on_cadre_settled(slot: int) -> void:
	refresh()
	if slot >= 0:
		board.pulse_slot(slot)


## Animates the coupon count to the run's current value and pulses it.
func _roll_coupons() -> void:
	_booklet.show_held(_app.controller.run.coupons())
	UiMotion.pulse(coupons)


## Called when coupons were spent elsewhere on the page; the count rolls down.
func _on_spent() -> void:
	_roll_coupons()
	shelf.reroll.disabled = not _shop.desk.can_reroll()
	books.show_shop(_app.controller.run)


## Called after a sale: refreshes the page, pulses the coupons and the freed board slot.
func _on_sold(campaign: bool) -> void:
	refresh()
	UiMotion.pulse(coupons)
	if not campaign:
		board.pulse_slot(_app.controller.run.held_cadres().size())


func _on_reroll() -> void:
	# A reroll frees the counter's cards, so wait for any purchase animation to finish.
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


## Opens the read-only deck sheet over the page.
func _open_deck() -> void:
	if not is_issuing():
		slip.hide_slip()
		deck.open_deck()


## Returns focus to the door, unless the sheet was over an open envelope, which takes
## focus back itself.
func _on_deck_closed() -> void:
	if not envelope_stall.is_busy():
		shelf.door.grab_focus()


## Called when the desk marks a card or a card joins the deck: refreshes the page and
## pulses the coupons.
func _on_chosen(_card_id: int) -> void:
	# An envelope plays this sound itself when it is acted out.
	if not envelope_stall.is_busy():
		Audio.play(AudioEvents.STORE_BUY)
	refresh()
	UiMotion.pulse(coupons)


## Called when an envelope is answered: refreshes the page and focuses the door.
func _on_envelope_settled() -> void:
	refresh()
	shelf.door.grab_focus()


## Leaves the black market for the state store, once nothing is animating or being chosen.
func _back() -> void:
	if not is_issuing() and _app.arrival.attempt("back"):
		_go(shelf.door.way_out(), RoomLeaving.light(), func() -> void: _app.back())


## Goes through the curtain to the black market, once nothing is animating or being chosen.
func _to_market() -> void:
	if is_issuing() or not _app.arrival.attempt("door"):
		return
	var dark: Color = RoomKit.ROOM.curtain_dark
	var show_market: Callable = func() -> void: _app.show_screen(ScreenId.BLACK_MARKET, false, dark)
	_go(shelf.curtain.get_global_rect().get_center(), dark, show_market)


## Leaves the store through the door for the next Quota, once nothing is animating or
## being chosen. The run leaves the store at once; the page transition follows.
func _leave() -> void:
	if is_issuing() or not _app.arrival.attempt("leave"):
		return
	_app.controller.leave_store()
	var light: Color = RoomLeaving.light()
	var show_intro: Callable = func() -> void: _app.show_screen(ScreenId.SET_INTRO, true, light)
	_go(shelf.door.way_out(), light, show_intro)


## Starts leaving the page through `exit_point`, fading to `fade_color`, then calls
## `show_next_screen`.
func _go(exit_point: Vector2, fade_color: Color, show_next_screen: Callable) -> void:
	_leaving = true
	slip.hide_slip()
	RoomLeaving.go(self, exit_point, fade_color, show_next_screen)
