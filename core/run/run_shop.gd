# gdlint: disable=max-public-methods
# Over 20 public methods: the counter's queries and commands, plus the seam tests and tools
# use to stock it.
class_name RunShop
extends RefCounted
## One shop counter between Sets (the state store or the black market). It holds the visit's
## Cadres and Directives and owns its Campaign, Reform and envelope counters and mark desk.
## Stock is not saved: a save in the shop replays the visit, which draws the same stock.

## Why a purchase, sale or pick is refused; OK means it goes through.
enum Reason {
	OK,
	NO_SUCH_SLOT,
	SOLD_OUT,
	TOO_POOR,
	CADRES_FULL,
	LEVELS_MAXED,
	CAMPAIGNS_FULL,
	## An envelope's plot card while the plot is full, and a pick with no envelope open.
	PLOT_FULL,
	NO_ENVELOPE,
	## A sale of a Cadre or Campaign the player does not hold.
	NOT_HELD,
	## A sale of a Cadre a debuff or boss holds this round.
	CADRE_BOUND,
	## A purchase of a Cadre or Campaign sold back this visit at either counter, or a Campaign
	## so sold kept from an envelope.
	SOLD_BACK,
	## The deck stall is closed, as in the tutorial.
	CLOSED,
	## A deck card of a rank the deck already holds the most copies of.
	AT_MOST,
	## The deck card to remove is not a deck card, or is a joker, which is never removed.
	NO_SUCH_CARD,
	JOKER,
}

## Stock marker for a slot already bought.
const SOLD: String = ""
## Divisor that turns a whole-number percent into a fraction.
const PERCENT: int = 100

## The counter's Campaigns, drawn on the shop stream before Reforms and envelopes.
var campaigns: CampaignCounter
## The counter's Reforms, drawn after Campaigns.
var reforms: ReformCounter
## The counter's envelopes, drawn last on the shop stream.
var envelopes: EnvelopeCounter
## The counter's mark desk, which marks one deck card the player chooses.
var desk: MarkDesk
## Cadre slots lost this visit to the finished Quota's Short Supply debuff. Set before the
## visit opens; stacks with rationing.
var short_cut: int = 0
## Number of free rerolls this visit, from the Back Door Cadre.
var free_rerolls: int = 0
## Cadres sold back this visit at either counter; none is offered again until the next visit.
var withheld: Array[String] = []

var _state: RunState
var _params: ShopParams
var _pool: Array[ModifierDef]
## Slots lost while rationing is in force.
var _ration_cut: int
var _stock: Array[String] = []
var _rerolls: int = 0
var _directives: Array[DirectiveDef]
var _directive_stock: Array[String] = []


func _init(
	state: RunState,
	params: ShopParams,
	pool: Array[ModifierDef],
	ration_cut: int = 0,
	directives: Array[DirectiveDef] = [],
	campaign_defs: Array[CampaignDef] = [],
	reform_defs: Array[ReformDef] = [],
	run: RunParams = RunDefaults.PARAMS
) -> void:
	_state = state
	_params = params
	_pool = pool
	_ration_cut = ration_cut
	_directives = directives
	campaigns = CampaignCounter.new(state, params, campaign_defs)
	reforms = ReformCounter.new(state, params, reform_defs)
	envelopes = EnvelopeCounter.new(state, params, directives, campaign_defs, run)
	envelopes.sold_back = campaigns
	desk = MarkDesk.new(state, params)


## Returns the Cadre slots this visit offers, less any rationing and Short Supply cuts.
func slot_count() -> int:
	return maxi(_params.slots - (_ration_cut if _state.rationed else 0) - short_cut, 0)


## Starts a visit with freshly drawn Cadres. Directives, Campaigns, Reforms and envelopes are
## drawn separately by stock_directives(), campaigns.draw(), reforms.draw() and envelopes.draw().
func open() -> void:
	_rerolls = 0
	withheld.clear()
	campaigns.withheld.clear()
	_directive_stock.clear()
	campaigns.clear()
	reforms.clear()
	envelopes.clear()
	_restock()


## Replaces the stock with these Cadre and Directive IDs. Only tests and tools call it.
func stock_with(cadres: Array[String], directives: Array[String]) -> void:
	_stock.assign(cadres)
	_directive_stock.assign(directives)


## Returns the Cadre IDs per slot; SOLD marks a slot already bought.
func stock() -> Array[String]:
	return _stock.duplicate()


## Returns the price of the Cadre in `slot`: its cost at price_percent, rounded up, then
## adjusted by the books.
func price(slot: int) -> int:
	return price_of(_state, _params, _definition(_stock[slot]).cost)


## True when the Cadre in `slot` has the top rarity.
func is_rare(slot: int) -> bool:
	if slot < 0 or slot >= _stock.size() or _stock[slot] == SOLD:
		return false
	return _definition(_stock[slot]).rarity == ModifierDef.Rarity.RARE


## Returns how many more of an item this counter will sell this run, or -1 when unlimited.
func left(modifier_id: String) -> int:
	if _params.stock_per_item <= 0:
		return -1
	return maxi(_params.stock_per_item - int(_state.store_sold.get(modifier_id, 0)), 0)


## Returns the next reroll's price: 0 while free rerolls last, then the price as if the free
## rerolls had been paid for.
func reroll_price() -> int:
	if _rerolls < free_rerolls:
		return 0
	return RunBooks.priced(_state, _params.reroll_base + _rerolls * _params.reroll_step)


## True when a reroll could change the counter: more offerable Cadres, Directives, Campaigns,
## Reforms or envelope items than there are slots, with room on the board where needed.
func reroll_changes() -> bool:
	var open_count: int = 0
	for definition: ModifierDef in _pool:
		if not _state.inventory.cadres.has(definition.id) and left(definition.id) != 0:
			open_count += 1
	if has_room() and open_count > slot_count():
		return true
	if campaigns.reroll_changes() or reforms.reroll_changes() or envelopes.reroll_changes():
		return true
	return _open_directives().size() > _params.directive_slots


## True when the player's board has room for another Cadre.
func has_room() -> bool:
	return _state.inventory.cadres.size() < RunReforms.cadre_slots(_state)


## Returns why the Cadre in `slot` cannot be bought, or OK.
func check_buy(slot: int) -> Reason:
	if slot < 0 or slot >= _stock.size():
		return Reason.NO_SUCH_SLOT
	if _stock[slot] == SOLD:
		return Reason.SOLD_OUT
	if withheld.has(_stock[slot]):
		return Reason.SOLD_BACK
	if not has_room():
		return Reason.CADRES_FULL
	if _state.coupons < price(slot):
		return Reason.TOO_POOR
	return Reason.OK


## Buys the Cadre in `slot` onto the player's board, or returns why it cannot be bought.
func buy(slot: int) -> Reason:
	var reason: Reason = check_buy(slot)
	if reason != Reason.OK:
		return reason
	_state.coupons -= price(slot)
	_state.inventory.cadres.append(_stock[slot])
	if _params.stock_per_item > 0:
		_state.store_sold[_stock[slot]] = int(_state.store_sold.get(_stock[slot], 0)) + 1
	_stock[slot] = SOLD
	return Reason.OK


## Returns what this counter pays for a held item listed at `cost`: sell_percent of its
## price here, rounded down, at least 1 coupon.
func sale_price(cost: int) -> int:
	return sale_of(_state, _params, cost)


## Returns what a counter with `params` pays for a held item listed at `cost`.
static func sale_of(state: RunState, params: ShopParams, cost: int) -> int:
	@warning_ignore("integer_division")
	return maxi(1, price_of(state, params, cost) * params.sell_percent / PERCENT)


## Returns what a counter with `params` charges for an item listed at `cost`: price_percent
## of the cost, rounded up, then adjusted by the books.
static func price_of(state: RunState, params: ShopParams, cost: int) -> int:
	@warning_ignore("integer_division")
	return RunBooks.priced(state, (cost * params.price_percent + PERCENT - 1) / PERCENT)


## Returns why the held Cadre at `index` cannot be sold here, or OK. `bound` lists the Cadres
## a debuff or boss currently holds, which cannot be sold.
func check_sell(index: int, definition: ModifierDef, bound: Array[String]) -> Reason:
	var cadre_ids: Array[String] = _state.inventory.cadres
	if (
		index < 0
		or index >= cadre_ids.size()
		or definition == null
		or definition.id != cadre_ids[index]
	):
		return Reason.NOT_HELD
	if bound.has(cadre_ids[index]):
		return Reason.CADRE_BOUND
	return Reason.OK


## Sells the held Cadre at `index` for sale_price() and removes it and its saved state. The
## caller must withhold it from both counters for this visit.
func sell(index: int, definition: ModifierDef, bound: Array[String]) -> Reason:
	var reason: Reason = check_sell(index, definition, bound)
	if reason != Reason.OK:
		return reason
	_state.coupons += sale_price(definition.cost)
	_state.inventory.cadres.remove_at(index)
	_state.cadre_memos.keep_only(_state.inventory.cadres)
	var sold: int = int(_state.store_sold.get(definition.id, 0))
	if sold > 1:
		_state.store_sold[definition.id] = sold - 1
	else:
		_state.store_sold.erase(definition.id)
	return Reason.OK


## Pays the reroll price and redraws all of the counter's stock, or returns TOO_POOR.
func reroll() -> Reason:
	if _state.coupons < reroll_price():
		return Reason.TOO_POOR
	_state.coupons -= reroll_price()
	_rerolls += 1
	_restock()
	stock_directives()
	campaigns.draw()
	reforms.draw()
	envelopes.draw()
	return Reason.OK


## Returns the Directive IDs per slot; SOLD marks one already issued.
func directive_stock() -> Array[String]:
	return _directive_stock.duplicate()


## Returns the price of the Directive in `slot`, adjusted by the books.
func directive_price(slot: int) -> int:
	return price_of(_state, _params, _directive(_directive_stock[slot]).cost)


## Returns why the Directive in `slot` cannot be issued, or OK.
func check_directive(slot: int) -> Reason:
	if slot < 0 or slot >= _directive_stock.size():
		return Reason.NO_SUCH_SLOT
	if _directive_stock[slot] == SOLD:
		return Reason.SOLD_OUT
	if EnvelopeContents.is_maxed(_state, _directive(_directive_stock[slot])):
		return Reason.LEVELS_MAXED
	if _state.coupons < directive_price(slot):
		return Reason.TOO_POOR
	return Reason.OK


## Pays for and issues the Directive in `slot`, or returns why it cannot.
func buy_directive(slot: int) -> Reason:
	var reason: Reason = check_directive(slot)
	if reason != Reason.OK:
		return reason
	_state.coupons -= directive_price(slot)
	issue(_state, _directive(_directive_stock[slot]))
	_directive_stock[slot] = SOLD
	return Reason.OK


## Raises every hand type of `directive` by one level.
static func issue(state: RunState, directive: DirectiveDef) -> void:
	for type: int in directive.hand_types:
		state.hand_levels.raise(type as Pattern.Type)


## Draws the visit's Directives. Called after every counter has drawn its Cadres and cards,
## so adding Directives does not change what a seed drew before them.
func stock_directives() -> void:
	var available: Array[DirectiveDef] = _open_directives()
	_directive_stock.clear()
	var stream: RandomStream = _state.streams.stream(RandomStreams.SHOP)
	while _directive_stock.size() < _params.directive_slots and not available.is_empty():
		var index: int = stream.next_int(0, available.size() - 1)
		_directive_stock.append(available[index].id)
		available.remove_at(index)


func _restock() -> void:
	# Held, withheld and sold-out Cadres are not offered.
	var excluded: Array[String] = _state.inventory.cadres.duplicate()
	excluded.append_array(withheld)
	for definition: ModifierDef in _pool:
		if left(definition.id) == 0:
			excluded.append(definition.id)
	_stock = draw(
		_pool,
		slot_count(),
		excluded,
		_params.rarity_weights,
		_state.streams.stream(RandomStreams.SHOP)
	)


## Returns the Directives with a hand type still below the top level, in pool order.
func _open_directives() -> Array[DirectiveDef]:
	return _directives.filter(
		func(directive: DirectiveDef) -> bool:
			return not EnvelopeContents.is_maxed(_state, directive)
	)


func _directive(directive_id: String) -> DirectiveDef:
	for directive: DirectiveDef in _directives:
		if directive.id == directive_id:
			return directive
	return null


func _definition(modifier_id: String) -> ModifierDef:
	for definition: ModifierDef in _pool:
		if definition.id == modifier_id:
			return definition
	return null


## Draws up to `count` distinct IDs not in `owned`, weighted by rarity.
static func draw(
	pool: Array[ModifierDef],
	count: int,
	owned: Array[String],
	weights: Array[int],
	stream: RandomStream
) -> Array[String]:
	var unowned: Array[ModifierDef] = pool.filter(
		func(definition: ModifierDef) -> bool: return not owned.has(definition.id)
	)
	var drawn: Array[String] = []
	while drawn.size() < count and not unowned.is_empty():
		var total: int = 0
		for definition: ModifierDef in unowned:
			total += weights[definition.rarity]
		var roll: int = stream.next_int(0, total - 1)
		for index: int in unowned.size():
			roll -= weights[unowned[index].rarity]
			if roll < 0:
				drawn.append(unowned[index].id)
				unowned.remove_at(index)
				break
	return drawn
