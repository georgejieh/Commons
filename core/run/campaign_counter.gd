class_name CampaignCounter
extends RefCounted
## One counter's Campaigns: drawn evenly from its pool after every other draw on the shop
## stream, redrawn by reroll, and bought at the counter's price. A held Campaign may be sold
## back here for part of its price; it is then not offered again that visit.

## Stock marker for a slot whose Campaign is already bought.
const SOLD: String = ""

## Campaigns sold back this visit, not offered again until the next.
var withheld: Array[String] = []

var _state: RunState
var _params: ShopParams
var _pool: Array[CampaignDef]
var _stock: Array[String] = []


func _init(state: RunState, params: ShopParams, pool: Array[CampaignDef]) -> void:
	_state = state
	_params = params
	_pool = pool


## Returns the Campaign IDs per slot; SOLD marks one already bought.
func stock() -> Array[String]:
	return _stock.duplicate()


## Returns what the Campaign in `slot` costs, with the run's price raises.
func price(slot: int) -> int:
	return RunShop.price_of(_state, _params, _campaign(_stock[slot]).cost)


## Returns true while the player can hold another Campaign.
func has_room() -> bool:
	return _state.inventory.consumables.size() < RunReforms.campaign_slots(_state)


## Returns true when a reroll could offer another Campaign the player has room for.
func reroll_changes() -> bool:
	return has_room() and _pool.size() > _params.campaign_offers


## Returns why `slot` cannot be bought (no slot, sold out, sold back, no room or too poor),
## or OK.
func check(slot: int) -> RunShop.Reason:
	if slot < 0 or slot >= _stock.size():
		return RunShop.Reason.NO_SUCH_SLOT
	if _stock[slot] == SOLD:
		return RunShop.Reason.SOLD_OUT
	if withheld.has(_stock[slot]):
		return RunShop.Reason.SOLD_BACK
	if not has_room():
		return RunShop.Reason.CAMPAIGNS_FULL
	if _state.coupons < price(slot):
		return RunShop.Reason.TOO_POOR
	return RunShop.Reason.OK


## Buys the Campaign in `slot` into the player's held Campaigns.
func buy(slot: int) -> RunShop.Reason:
	var reason: RunShop.Reason = check(slot)
	if reason != RunShop.Reason.OK:
		return reason
	_state.coupons -= price(slot)
	_state.inventory.consumables.append(_stock[slot])
	_stock[slot] = SOLD
	return RunShop.Reason.OK


## Returns why the held Campaign at `index` cannot be sold here, or OK.
func check_sell(index: int, definition: CampaignDef) -> RunShop.Reason:
	var held: Array[String] = _state.inventory.consumables
	if index < 0 or index >= held.size() or definition == null or definition.id != held[index]:
		return RunShop.Reason.NOT_HELD
	return RunShop.Reason.OK


## Sells the held Campaign at `index` for RunShop.sale_of() its cost.
func sell(index: int, definition: CampaignDef) -> RunShop.Reason:
	var reason: RunShop.Reason = check_sell(index, definition)
	if reason != RunShop.Reason.OK:
		return reason
	_state.coupons += sale_price(definition)
	_state.inventory.consumables.remove_at(index)
	return RunShop.Reason.OK


## Returns what the player is paid for selling the held Campaign here.
func sale_price(definition: CampaignDef) -> int:
	return RunShop.sale_of(_state, _params, definition.cost)


## Empties the counter's stock, as when the visit ends.
func clear() -> void:
	_stock.clear()


## Draws the visit's Campaigns evenly from the pool. The run loop calls it last on the shop
## stream, so it does not change any other draw.
func draw() -> void:
	var candidates: Array[CampaignDef] = _pool.filter(
		func(campaign: CampaignDef) -> bool: return not withheld.has(campaign.id)
	)
	_stock.clear()
	var stream: RandomStream = _state.streams.stream(RandomStreams.SHOP)
	while _stock.size() < _params.campaign_offers and not candidates.is_empty():
		var index: int = stream.next_int(0, candidates.size() - 1)
		_stock.append(candidates[index].id)
		candidates.remove_at(index)


func _campaign(campaign_id: String) -> CampaignDef:
	for campaign: CampaignDef in _pool:
		if campaign.id == campaign_id:
			return campaign
	return null
