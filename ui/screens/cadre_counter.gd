class_name CadreCounter
extends RefCounted
## Cadres on a shop's back shelf: three framed prints (StoreCard) bought with coupons, sealed
## red for the state store and black for the black market. A purchase plays out over the page:
## coupons roll down, the card is sealed, then it shrinks to its place on the board. Reduced
## motion skips to the result. A black market Cadre that needs a rank asks for one first.

## Coupons were paid for a card being played out; the page rolls them down.
signal paid
## A purchase is over: the page shows the run again, and the board place `slot` swells if it
## is one (otherwise -1).
signal settled(slot: int)

## Width the seal is printed at, in pixels.
const SEAL_WIDTH: float = 250.0
## Seconds the seal stays on a bought card.
const SEAL_HOLD: float = 0.42
## Seconds a bought card takes to shrink to its place on the board.
const PIN_TIME: float = 0.3
## Scale a bought card shrinks to on its way to the board.
const PIN_SCALE: float = 0.3
## Pixels between the cards on the counter.
const GAP: int = 28
## Number of places on the shelf; unused ones stay bare.
const PLACES: int = 3

## The counter's cards, for the page to place.
var row: HBoxContainer = HBoxContainer.new()
## Seal pressed on a bought card; it is placed over the page.
var seal: InkSeal = InkSeal.new()
## Rank question a black market Cadre asks; it is placed over the page.
var picker: RankPicker = RankPicker.new()

var _shop: StallContext
var _board: NoticeBoard
## The page the purchase plays over.
var _host: Control
## True while a purchase plays out; the counter accepts no second one.
var _busy: bool = false


## Sets the counter up for `shop`, flying bought cards to `board` over `host`.
func setup(shop: StallContext, board: NoticeBoard, host: Control) -> void:
	_shop = shop
	_board = board
	_host = host
	row.add_theme_constant_override("separation", GAP)
	var seal_word: String = tr("market.paid" if shop.market else "store.approved")
	seal.prepare(seal_word, _ink(), SEAL_WIDTH)


## True while a purchase plays out or a rank is being asked.
func is_busy() -> bool:
	return _busy or picker.is_open()


## True while a purchase plays out, for tests.
func is_buying() -> bool:
	return _busy


## Lays out the counter's stock, or an empty-counter note. In the state store, notes on why
## stock is short hang on the empty places.
func show_stock() -> void:
	ScreenKit.clear(row)
	var stock: Array[String] = _shop.desk.stock()
	for slot: int in stock.size():
		var buy: Callable = func(panel: Control) -> void: _buy(slot, panel)
		var card: Control = StoreCard.make(
			_shop.controller, _shop.desk, slot, stock[slot], _shop.slip, buy, _ink()
		)
		row.add_child(card)
	var notes: Array[String] = []
	if not _shop.market:
		notes = StoreNotes.shortages(_shop.controller)
	var filled: int = stock.size() + (1 if stock.is_empty() else 0)
	for place: int in range(stock.size(), PLACES):
		var note_index: int = place - filled
		var note: String = (
			notes[note_index] if note_index >= 0 and note_index < notes.size() else ""
		)
		var bare: EmptyPlace = EmptyPlace.new(false, note)
		row.add_child(bare)
		if stock.is_empty() and place == 0:
			bare.add_child(_nothing())


## The first Cadre that can be looked at, or null when there is none.
func first_card() -> Control:
	for card: Node in row.get_children():
		if not card is EmptyPlace:
			return card as Control
	return null


## Returns a clipboard saying the counter is empty, hung over the bare places.
func _nothing() -> Control:
	var label: Label = ScreenKit.styled(tr("market.empty"), CommonsTheme.TITLE)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var notice: PanelContainer = RoomKit.clipboard()
	notice.add_child(label)
	notice.position.y = EmptyPlace.NAIL_DOWN
	return notice


## Ink the counter seals in: red for the state store, black for the black market.
func _ink() -> Color:
	return ScreenKit.INK if _shop.market else ScreenKit.RED


## Buys the Cadre in `slot` and plays out the purchase. `rank` is the rank a black market
## Cadre needs, or Ranks.INVALID when not yet asked.
func _buy(slot: int, panel: Control, rank: int = Ranks.INVALID) -> void:
	if _shop.busy.call() or (rank == Ranks.INVALID and not _shop.app.arrival.attempt("buy", slot)):
		return
	var controller: RunController = _shop.controller
	var desk: ShopDesk = _shop.desk
	if rank == Ranks.INVALID and _shop.market and controller.items.needs_rank(desk.stock()[slot]):
		var cadre_name: String = tr("modifier.%s.name" % desk.stock()[slot])
		var on_picked: Callable = func(picked: int) -> void: _buy(slot, panel, picked)
		picker.ask(tr("store.pick_rank").format({"name": cadre_name}), panel, on_picked)
		return
	var held_count: int = controller.run.held_cadres().size()
	if _shop.market:
		controller.market_buy(slot, rank)
	else:
		controller.buy(slot)
	if controller.run.held_cadres().size() == held_count:
		settled.emit(-1)
		return
	Audio.play(AudioEvents.STORE_BUY)
	_shop.slip.hide_for(panel)
	if UiMotion.reduced():
		settled.emit(-1)
		return
	_busy = true
	paid.emit()
	_fly(panel, held_count)


## Seals the card, then shrinks it to the board's place for it.
func _fly(panel: Control, place: int) -> void:
	var middle: Vector2 = panel.global_position + panel.size / 2.0
	seal.position = middle - _host.global_position - seal.size / 2.0
	_host.move_child(seal, -1)
	seal.press()
	RoomAnswer.centre(panel)
	panel.z_index = ScreenKit.LAYER_LIFTED
	var target: Vector2 = panel.position + _board.slot_center(place) - middle
	var tween: Tween = _host.create_tween()
	tween.tween_interval(SEAL_HOLD)
	tween.tween_callback(seal.hide)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "position", target, PIN_TIME)
	tween.parallel().tween_property(panel, "scale", Vector2.ONE * PIN_SCALE, PIN_TIME)
	tween.tween_callback(_pinned.bind(place))


## The card has reached the board: the counter shows the gap and the board shows the card.
func _pinned(place: int) -> void:
	_busy = false
	settled.emit(place)
