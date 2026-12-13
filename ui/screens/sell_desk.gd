class_name SellDesk
extends RefCounted
## Sell-back of held items in either shop. Each held Cadre on the board and each held
## Campaign in the tray gets a SellTag showing its price. Sales go through the run
## controller; the CADRE_SOLD and CAMPAIGN_SOLD events trigger `sold`. Tags are refreshed
## whenever the tray lays out its items again.

## A sale went through. `campaign` is true for a Campaign, false for a Cadre.
signal sold(campaign: bool)

var _app: App
var _market: bool = false
var _desk: ShopDesk
var _board: NoticeBoard
var _tray: CampaignTray
var _slip: DetailSlip
var _busy: Callable
var _tags: Dictionary[Control, SellTag] = {}


## Attaches tags to the items held on `board` and `tray`.
func setup(shop: StallContext, board: NoticeBoard, tray: CampaignTray) -> void:
	_app = shop.app
	_market = shop.market
	_desk = shop.desk
	_board = board
	_tray = tray
	_slip = shop.slip
	_busy = shop.busy
	shop.controller.event_emitted.connect(_on_event)
	tray.refreshed.connect(refresh)


## Updates every held item's tag with its current sale price.
func refresh() -> void:
	var controller: RunController = _app.controller
	var cadres: Array[String] = controller.run.held_cadres()
	var index: int = 0
	for node: Node in _board.get_children():
		if not node is TipHost:
			continue
		var tag: SellTag = _tag(node as Control, false)
		if index < cadres.size():
			var paid: int = _desk.sale(index)
			tag.offer(paid, "" if paid > 0 else tr("store.sell.bound"), cadres[index])
		else:
			tag.withdraw()
		index += 1
	var held: Array[String] = controller.items.held_campaigns()
	for slot: int in _tray.campaign_count():
		var tag: SellTag = _tag(_tray.leaflet(slot), true)
		if slot < held.size():
			tag.offer(_desk.sale(slot, true), "", held[slot])
		else:
			tag.withdraw()


## The tag on a held item's paper (a board card or tray leaflet), for tests.
func tag_on(paper: Control) -> SellTag:
	return _tags.get(paper)


func _tag(paper: Control, campaign: bool) -> SellTag:
	if _tags.has(paper):
		return _tags[paper]
	var tag: SellTag = SellTag.attach(paper)
	tag.confirmed.connect(_sell.bind(paper, campaign))
	tag.focus_changed.connect(_explain.bind(paper, campaign))
	_tags[paper] = tag
	return tag


## Index of `paper` among the held items of its kind, or -1.
func _index(paper: Control, campaign: bool) -> int:
	if campaign:
		return (paper as CampaignLeaflet).slot
	var index: int = 0
	for node: Node in _board.get_children():
		if node == paper:
			return index
		if node is TipHost:
			index += 1
	return -1


func _sell(paper: Control, campaign: bool) -> void:
	# The tutorial refuses a sale unless it is on the sell step.
	if bool(_busy.call()) or not _app.arrival.attempt("sell"):
		return
	var index: int = _index(paper, campaign)
	if campaign:
		_app.controller.sell_campaign(index, _market)
	else:
		_app.controller.sell_cadre(index, _market)


## Shows the focused item's rules in the shop's slip, for keyboard and gamepad.
func _explain(focused: bool, paper: Control, campaign: bool) -> void:
	if not focused:
		_slip.hide_for(paper)
		return
	var index: int = _index(paper, campaign)
	var controller: RunController = _app.controller
	if campaign:
		var held: Array[String] = controller.items.held_campaigns()
		if index >= 0 and index < held.size():
			var id: String = held[index]
			_slip.show_for(
				paper, controller.texts.campaign_name(id), controller.texts.campaign_text(id)
			)
		return
	var cadres: Array[String] = controller.run.held_cadres()
	if index >= 0 and index < cadres.size():
		var title: String = tr("modifier.%s.name" % cadres[index])
		_slip.show_for(paper, title, ScreenKit.rule_text(controller, cadres[index]))


func _on_event(event: RunEvent) -> void:
	var kind: RunEvent.Type = event.type
	if kind != RunEvent.Type.CADRE_SOLD and kind != RunEvent.Type.CAMPAIGN_SOLD:
		return
	Audio.play(AudioEvents.STORE_BUY)
	_slip.hide_slip()
	sold.emit(kind == RunEvent.Type.CAMPAIGN_SOLD)
