class_name RunStoreView
extends RefCounted
## Read-only view of this visit's shops: shelves, desks, stock and the deck the state store
## exchanges cards in. RunController builds it for each run as controller.store.

var _loop: RunLoop


func _init(loop: RunLoop) -> void:
	_loop = loop


## The desk of the black market if market is true, else of the state store.
func desk(market: bool) -> ShopDesk:
	if market:
		var upgrades: PlotUpgradeParams = RunDefaults.PLOT_UPGRADES
		var at_market: ShopDesk = ShopDesk.new(
			_loop.visit.market, _loop.state, upgrades, _loop.visit.stall
		)
		at_market.bound = _loop.debuffs.confiscated_ids()
		return at_market
	var at_store: ShopDesk = ShopDesk.new(_loop.visit.shop, _loop.state)
	at_store.bound = _loop.debuffs.confiscated_ids()
	return at_store


## The store's stock per slot, an empty ID for a sold slot.
func store_stock() -> Array[String]:
	return _loop.visit.shop.stock()


## True when the state store's Cadre in slot can be bought now.
func can_buy(slot: int) -> bool:
	return _loop.visit.shop.check_buy(slot) == RunShop.Reason.OK


## Cadres Short Supply keeps off the state store's counter this visit.
func short_supply() -> int:
	return _loop.visit.shop.short_cut


## The Campaigns for sale at the black market if market is true, else at the state store.
func campaign_shelf(market: bool) -> CampaignShelf:
	return CampaignShelf.new(_loop.visit.market.campaigns if market else _loop.visit.shop.campaigns)


## The Reforms for sale at the state store.
func reform_shelf() -> ReformShelf:
	return ReformShelf.new(_loop.visit.shop.reforms)


## The envelopes for sale at the black market if market is true, else at the state store.
func envelope_shelf(market: bool) -> EnvelopeShelf:
	var counter: RunShop = _loop.visit.market if market else _loop.visit.shop
	return EnvelopeShelf.new(counter.envelopes, RunLoop.PLAYER, market)


## The shelf with an open envelope, or null when none is open.
func opened_envelope() -> EnvelopeShelf:
	for market: bool in [false, true]:
		var shelf: EnvelopeShelf = envelope_shelf(market)
		if shelf.is_open():
			return shelf
	return null


## View of the black market's desk if market is true, else of the state store's.
func mark_desk(market: bool) -> DeskView:
	return DeskView.new((_loop.visit.market if market else _loop.visit.shop).desk, _loop.state)


## The state store's stall of deck cards.
func deck_stall() -> DeckStallView:
	return DeckStallView.new(_loop.visit.deck_stall)


## The 54 deck cards in slot order as the next deal will find them: copies with the run's
## saved marks and the state store's exchanges applied.
func deck_cards() -> Array[CardInstance]:
	var cards: Array[CardInstance] = _loop.state.deck.cards()
	_loop.state.card_marks.apply(cards)
	return cards


## The standard deck's card that the state store replaced in `slot`, or null if the slot is
## unchanged.
func replaced(slot: int) -> CardInstance:
	if not _loop.state.deck.changed_slots().has(slot):
		return null
	return Deck.new().card(slot)


## How many slots of the deck hold a card the state store put there.
func exchanged_count() -> int:
	return _loop.state.deck.changed_slots().size()
