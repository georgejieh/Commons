class_name RunShopVisit
extends RefCounted
## A visit to the shops between Sets: the state store, black market, plot stall and deck
## stall, and what each purchase and sale does to the run. Also serves reeducation in a
## visit's place. Each command returns whether it was done and changes nothing if not.

## The state store counter. Read it freely; buy and reroll through the loop's commands.
var shop: RunShop
## The black market counter, open for the same visit as the state store.
var market: RunShop
## The black market's plot cards.
var stall: PlotStall
## The state store's cards for the communal deck.
var deck_stall: DeckStall

var _state: RunState
var _log: SetLog
var _stack: ModifierStack
var _meters: MeterTable
var _params: RunParams
var _pools: RunPools
var _debuffs: RunDebuffs
var _tutorial: RunTutorial


func _init(
	state: RunState,
	set_log: SetLog,
	stack: ModifierStack,
	meters: MeterTable,
	params: RunParams,
	pools: RunPools,
	debuffs: RunDebuffs,
	tutorial: RunTutorial
) -> void:
	_state = state
	_log = set_log
	_stack = stack
	_meters = meters
	_params = params
	_pools = pools
	_debuffs = debuffs
	_tutorial = tutorial
	shop = RunShop.new(
		state,
		pools.store,
		pools.store_cadres,
		meters.rationing_shop_cut,
		pools.directives,
		pools.store_campaigns,
		pools.reforms,
		params
	)
	var no_directives: Array[DirectiveDef] = []
	var no_reforms: Array[ReformDef] = []
	market = RunShop.new(
		state,
		pools.market,
		pools.market_cadres,
		0,
		no_directives,
		pools.market_campaigns,
		no_reforms,
		params
	)
	stall = PlotStall.new(state, pools.plot_cards, params)
	deck_stall = DeckStall.new(state, pools.deck_cards, params)


## Opens both counters and the stalls for a visit, with freshly drawn stock.
func open() -> void:
	shop.short_cut = RunDebuffs.store_cut(_state, RunDefinitions.modifiers, RunLoop.PLAYER)
	shop.open()
	market.open()
	_read_shop_rules()
	stall.open()
	# Drawn after the Cadres and cards on the shop stream, so they do not change that stock.
	shop.stock_directives()
	shop.campaigns.draw()
	market.campaigns.draw()
	shop.reforms.draw()
	# Envelopes are drawn last, so they do not change any earlier draw.
	shop.envelopes.draw()
	market.envelopes.draw()
	# The desks and the deck stall draw on their own streams; the tutorial has none of them.
	shop.desk.open(_tutorial != null)
	market.desk.open(_tutorial != null)
	deck_stall.open(_tutorial != null)


## Returns the open envelope's counter, or null if none is open.
func open_envelope() -> EnvelopeCounter:
	for counter: RunShop in [shop, market]:
		if counter.envelopes.is_open():
			return counter.envelopes
	return null


## Serves owed reeducation instead of the shop: empties the plot and exchanges one held Cadre,
## chosen on the events stream, for one the player does not hold.
func reeducate() -> void:
	_state.reeducation_due = false
	_state.inventory.plot.clear()
	var exchanged: PackedStringArray = Reeducation.change_cadre(
		_state.inventory, _pools.exchange(), _state.streams.stream(RandomStreams.EVENTS)
	)
	_state.cadre_memos.keep_only(_state.inventory.cadres)
	_log.add(RunEvent.new(RunEvent.Type.REEDUCATED, RunLoop.PLAYER, 0, 0.0, ">".join(exchanged)))


## Buys the state store's Cadre in `slot`.
func buy(slot: int) -> bool:
	var cadre: ModifierDef = _stocked(shop, slot)
	if shop.buy(slot) != RunShop.Reason.OK:
		return false
	RunCadres.bought(_state, cadre, Ranks.INVALID)
	_read_shop_rules()
	return true


## Rerolls the state store's Cadres.
func reroll() -> bool:
	return shop.reroll() == RunShop.Reason.OK


## Issues the state store's Directive in `slot`.
func directive(slot: int) -> bool:
	return shop.buy_directive(slot) == RunShop.Reason.OK


## Buys the state store's Campaign in `slot`.
func campaign_buy(slot: int) -> bool:
	return shop.campaigns.buy(slot) == RunShop.Reason.OK


## Enacts the state store's Reform in `slot`.
func reform(slot: int) -> bool:
	return shop.reforms.buy(slot) == RunShop.Reason.OK


## Buys the state store's envelope in `slot` and opens it.
func envelope_buy(slot: int) -> bool:
	return shop.envelopes.buy(slot) == RunShop.Reason.OK


## Buys the black market's Cadre in `slot`, with `rank` when the Cadre asks for one.
func market_buy(slot: int, rank: int) -> bool:
	var cadre: ModifierDef = _stocked(market, slot)
	if not RunCadres.rank_fits(cadre, rank) or market.buy(slot) != RunShop.Reason.OK:
		return false
	RunCadres.bought(_state, cadre, rank)
	_read_shop_rules()
	_market_bought()
	return true


## Rerolls the black market's Cadres.
func market_reroll() -> bool:
	return market.reroll() == RunShop.Reason.OK


## Buys the black market's Campaign in `slot`.
func market_campaign(slot: int) -> bool:
	return _market_bought_if(market.campaigns.buy(slot) == RunShop.Reason.OK)


## Buys the black market's Parcel in `slot` and opens it.
func market_envelope(slot: int) -> bool:
	return _market_bought_if(market.envelopes.buy(slot) == RunShop.Reason.OK)


## Buys the plot stall's card in `slot` for the private plot.
func plot_card(slot: int) -> bool:
	return _market_bought_if(stall.buy(slot) == PlotStall.Reason.OK)


## Buys one step of the private-plot upgrade `kind`.
func upgrade(kind: String) -> bool:
	return _market_bought_if(PlotUpgrades.buy(_state, kind, RunDefaults.PLOT_UPGRADES))


## Sells the held Cadre at `index` to the state store, or to the black market if `at_market`.
func sell_cadre(index: int, at_market: bool) -> bool:
	var counter: RunShop = market if at_market else shop
	var held_ids: Array[String] = _state.inventory.cadres
	var cadre_id: String = held_ids[index] if index >= 0 and index < held_ids.size() else ""
	var definition: ModifierDef = RunDefinitions.modifiers.get(cadre_id)
	var paid: int = 0 if definition == null else counter.sale_price(definition.cost)
	if counter.sell(index, definition, _debuffs.confiscated_ids()) != RunShop.Reason.OK:
		return false
	shop.withheld.append(cadre_id)
	market.withheld.append(cadre_id)
	_read_shop_rules()
	_log.add(RunEvent.new(RunEvent.Type.CADRE_SOLD, RunLoop.PLAYER, paid, 0.0, cadre_id))
	return true


## Sells the held Campaign at `index` to the state store, or to the black market if `at_market`.
func sell_campaign(index: int, at_market: bool) -> bool:
	var counter: CampaignCounter = market.campaigns if at_market else shop.campaigns
	var held_ids: Array[String] = _state.inventory.consumables
	var campaign_id: String = held_ids[index] if index >= 0 and index < held_ids.size() else ""
	var definition: CampaignDef = RunDefinitions.campaigns.get(campaign_id)
	var paid: int = 0 if definition == null else counter.sale_price(definition)
	if counter.sell(index, definition) != RunShop.Reason.OK:
		return false
	shop.campaigns.withheld.append(campaign_id)
	market.campaigns.withheld.append(campaign_id)
	_log.add(RunEvent.new(RunEvent.Type.CAMPAIGN_SOLD, RunLoop.PLAYER, paid, 0.0, campaign_id))
	return true


## Marks the deck card `card_id` at the state store's desk, or the black market's if `at_market`.
func mark_card(card_id: int, at_market: bool) -> bool:
	var desk: MarkDesk = (market if at_market else shop).desk
	var paid: int = desk.price()
	if desk.mark(card_id, RunLoop.PLAYER) != MarkDesk.Reason.OK:
		return false
	var value: int = CardInstance.mark_value(desk.offer)
	var text: String = str(card_id)
	_log.add(RunEvent.new(RunEvent.Type.DECK_CARD_MARKED, RunLoop.PLAYER, value, paid, text))
	if at_market:
		_market_bought()
	return true


## Buys the state store's card in `slot` for the communal deck, replacing the deck card in
## slot `out`.
func deck_card(slot: int, out: int) -> bool:
	return deck_stall.buy(slot, out) == RunShop.Reason.OK


## Applies the held Cadres' effects on this visit's counters. Called when the visit opens and
## after each Cadre purchase, so a new Cadre (such as Back Door) works at once.
func _read_shop_rules() -> void:
	var rules: ShopContext = RunCadres.shop_rules(_state, RunDefinitions.modifiers, RunLoop.PLAYER)
	market.free_rerolls = rules.free_market_rerolls


## Returns the Cadre in the counter's `slot`, or null if the slot is empty or sold.
func _stocked(counter: RunShop, slot: int) -> ModifierDef:
	var stock: Array[String] = counter.stock()
	if slot < 0 or slot >= stock.size() or stock[slot] == RunShop.SOLD:
		return null
	return RunDefinitions.modifiers[stock[slot]]


## Applies the black-market purchase penalty if `was_bought`, and returns it.
func _market_bought_if(was_bought: bool) -> bool:
	if was_bought:
		_market_bought()
	return was_bought


## Adds Resentment for a black-market purchase and counts it if made during a famine. In the
## tutorial Denunciation also rises by the tutorial's own row.
func _market_bought() -> void:
	Resentment.add(
		_state,
		RunDefaults.RESENTMENT.private_purchase,
		Resentment.PRIVATE_PURCHASE,
		RunDefaults.RESENTMENT,
		_log.events()
	)
	CorruptionEvents.note_purchase(_state, _meters.famine)
	if _tutorial != null:
		RunMeters.apply_amount(
			_state,
			RunTutorial.DENUNCIATION_ROW,
			_tutorial.denunciation(),
			_meters,
			_stack,
			_params,
			RunLoop.PLAYER,
			_log.events()
		)
