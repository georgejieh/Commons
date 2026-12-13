class_name ReformStall
extends RefCounted
## The store's Reform offer as a decree poster on the counter, plus the strip of Reforms in
## force. Buying stamps the decree "Enacted", then it flies onto the strip. With reduced motion
## it goes straight to the result. The screen takes no other purchase while it plays.

## Emitted when coupons were spent, so the screen can update the count.
signal spent

## Width of the Enacted seal, in pixels.
const SEAL_WIDTH: float = 112.0
## Seconds the seal stays on the decree before it flies.
const SEAL_HOLD: float = 0.42
## Seconds the decree takes to fly and shrink onto the strip.
const PIN_TIME: float = 0.34
## Scale the decree shrinks to when it lands on the strip.
const PIN_SCALE: float = 0.2

## The offers, one CounterPanel each.
var offers: HBoxContainer = HBoxContainer.new()
## Strip of Reforms in force; the screen places it in its notes column.
var strip: ReformStrip = ReformStrip.new()

var _app: App
var _shelf: ReformShelf = null
var _slip: DetailSlip
var _screen_busy: Callable
var _seal: InkSeal = InkSeal.new()
var _busy: bool = false


## Binds the stall to `shop`. The black market has no Reform offers, so it only shows the strip.
func setup(shop: StallContext) -> void:
	_app = shop.app
	_slip = shop.slip
	_screen_busy = shop.busy
	if not shop.market:
		_shelf = shop.controller.store.reform_shelf()
	offers.add_theme_constant_override("separation", 12)
	strip.described.connect(_describe_held)
	strip.left.connect(_slip.hide_for)
	_seal.prepare(tr("reform.enacted"), ScreenKit.RED, SEAL_WIDTH)
	_seal.top_level = true
	_seal.z_index = ScreenKit.LAYER_OVER
	offers.add_child(_seal)


## True while a bought decree animates; no other purchase is accepted.
func is_busy() -> bool:
	return _busy


## The "Enacted" seal, for tests.
func seal() -> InkSeal:
	return _seal


## Rebuilds the offers and the strip from the run.
func show_offer() -> void:
	strip.show_reforms(_app.controller)
	if _shelf == null:
		return
	for child: Node in offers.get_children():
		if child != _seal:
			offers.remove_child(child)
			child.queue_free()
	var stock: Array[String] = _shelf.stock()
	for slot: int in stock.size():
		offers.add_child(_offer(slot, stock[slot]))


## The offer panel in `slot`, or null when there is none.
func panel(slot: int) -> CounterPanel:
	var index: int = 0
	for child: Node in offers.get_children():
		if child is CounterPanel:
			if index == slot:
				return child as CounterPanel
			index += 1
	return null


func _offer(slot: int, reform_id: String) -> CounterPanel:
	var counter_panel: CounterPanel = CounterPanel.new()
	if reform_id.is_empty():
		counter_panel.sold(CounterPanel.Look.DECREE, tr("reform.enacted"))
		return counter_panel
	var controller: RunController = _app.controller
	counter_panel.offer(
		CounterPanel.Look.DECREE,
		tr("reform.eyebrow"),
		reform_id,
		controller.texts.reform_name(reform_id),
		controller.texts.reform_text(reform_id),
		tr("store.buy").format({"price": _shelf.price(slot)})
	)
	var coupons: int = controller.run.coupons()
	BuyTicket.dress(counter_panel.buy, _shelf.can_buy(slot), _shelf.price(slot), coupons)
	counter_panel.buy.pressed.connect(_buy.bind(slot, counter_panel))
	counter_panel.described.connect(_describe)
	counter_panel.left.connect(_slip.hide_for)
	return counter_panel


func _describe(described: CounterPanel) -> void:
	_slip.show_for(described, described.title, described.rule)


func _describe_held(tag: Control, reform_id: String) -> void:
	var controller: RunController = _app.controller
	_slip.show_for(
		tag, controller.texts.reform_name(reform_id), controller.texts.reform_text(reform_id), false
	)


# Enacts the offer, then stamps the decree and flies it onto the strip.
func _buy(slot: int, offered: CounterPanel) -> void:
	if _busy or _screen_busy.call():
		return
	var held: int = _app.controller.items.held_reforms().size()
	if _app.controller.reform(slot) != RunController.OK:
		show_offer()
		return
	Audio.play(AudioEvents.STORE_BUY)
	spent.emit()
	_slip.hide_for(offered)
	if UiMotion.reduced():
		show_offer()
		strip.pulse(held)
		return
	_busy = true
	offered.buy.disabled = true
	_seal.global_position = offered.global_position + offered.size / 2.0 - _seal.size / 2.0
	_seal.press()
	offered.pivot_offset = offered.size / 2.0
	offered.z_index = ScreenKit.LAYER_LIFTED
	var offer_centre: Vector2 = offered.global_position + offered.size / 2.0
	var target_position: Vector2 = offered.position + strip.next_center() - offer_centre
	var tween: Tween = offered.create_tween()
	tween.tween_interval(SEAL_HOLD)
	tween.tween_callback(_seal.hide)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(offered, "position", target_position, PIN_TIME)
	tween.parallel().tween_property(offered, "scale", Vector2.ONE * PIN_SCALE, PIN_TIME)
	tween.tween_callback(_pinned.bind(held))


func _pinned(index: int) -> void:
	_busy = false
	show_offer()
	strip.pulse(index)
