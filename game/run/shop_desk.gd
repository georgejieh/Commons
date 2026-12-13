class_name ShopDesk
extends RefCounted
## Read-only view of one shop counter (the state store's or the black market's): stock,
## prices and what can be bought now. Buying goes through RunController's commands.

## IDs of held Cadres that a debuff or boss has locked, so they cannot be sold.
var bound: Array[String] = []
## Cadres sold back this visit, which cannot be bought again until the next visit.
var sold_back: Array[String]:
	get:
		return _shop.withheld.duplicate()

var _shop: RunShop
var _state: RunState
## Plot upgrades this counter sells, or null if none.
var _upgrades: PlotUpgradeParams
## Plot cards this counter sells, or null if none.
var _stall: PlotStall


func _init(
	shop: RunShop, state: RunState, upgrades: PlotUpgradeParams = null, stall: PlotStall = null
) -> void:
	_shop = shop
	_state = state
	_upgrades = upgrades
	_stall = stall


## IDs per slot, an empty ID for a slot already sold.
func stock() -> Array[String]:
	return _shop.stock()


## The price in coupons of the item in slot.
func price(slot: int) -> int:
	return _shop.price(slot)


## True when the item in slot can be bought now.
func can_buy(slot: int) -> bool:
	return _shop.check_buy(slot) == RunShop.Reason.OK


## True if the item in `slot` is a rare Cadre, which the screen marks Scarce.
func is_scarce(slot: int) -> bool:
	return _shop.is_rare(slot)


## Coupons this counter pays for the held Cadre at `index`, or the held Campaign when
## `campaign` is true. 0 if there is no such item or it cannot be sold now.
func sale(index: int, campaign: bool = false) -> int:
	if campaign:
		var held: CampaignDef = _held_campaign(index)
		if _shop.campaigns.check_sell(index, held) != RunShop.Reason.OK:
			return 0
		return _shop.campaigns.sale_price(held)
	var definition: ModifierDef = _held_cadre(index)
	if _shop.check_sell(index, definition, bound) != RunShop.Reason.OK:
		return 0
	return _shop.sale_price(definition.cost)


func _held_cadre(index: int) -> ModifierDef:
	var held: Array[String] = _state.inventory.cadres
	if index < 0 or index >= held.size():
		return null
	return RunDefinitions.modifiers.get(held[index])


func _held_campaign(index: int) -> CampaignDef:
	var held: Array[String] = _state.inventory.consumables
	if index < 0 or index >= held.size():
		return null
	return RunDefinitions.campaigns.get(held[index])


## Coupon cost of rerolling the counter.
func reroll_price() -> int:
	return _shop.reroll_price()


## True when the player can afford a reroll and it would change the stock.
func can_reroll() -> bool:
	if not _shop.reroll_changes():
		return false
	return _state.coupons >= _shop.reroll_price()


## Directive IDs per slot, an empty ID for one already issued.
func directive_stock() -> Array[String]:
	return _shop.directive_stock()


## The price in coupons of the Directive in slot.
func directive_price(slot: int) -> int:
	return _shop.directive_price(slot)


## True when the Directive in slot can be bought now.
func can_buy_directive(slot: int) -> bool:
	return _shop.check_directive(slot) == RunShop.Reason.OK


## How many cards for the private plot are on offer here.
func plot_card_count() -> int:
	return 0 if _stall == null else _stall.offers.count()


## A placeholder card for the plot card in `slot`, or null if sold.
func plot_card(slot: int) -> CardInstance:
	if _stall.offers.rank(slot) == CardOffers.SOLD:
		return null
	# Placeholder ID; the card gets its real plot ID when bought.
	return CardInstance.new(
		-1 - slot, _stall.offers.rank(slot), _stall.offers.suit(slot), CardInstance.Origin.PLOT
	)


## Coupon price of the plot card in `slot`.
func plot_card_price(slot: int) -> int:
	return _stall.offers.price(slot)


## True when the plot card in slot can be bought now.
func can_buy_plot_card(slot: int) -> bool:
	return _stall.check_buy(slot) == PlotStall.Reason.OK


## Number of cards in the private plot.
func plot_size() -> int:
	return _state.inventory.plot.size()


## Maximum number of cards the private plot can hold.
func plot_capacity() -> int:
	return PlotSwap.capacity(_state, RunDefaults.PARAMS)


## Kinds of plot upgrade sold here.
func upgrade_kinds() -> PackedStringArray:
	return PlotUpgrades.KINDS if _upgrades != null else PackedStringArray()


## Coupon price of the next plot upgrade of this kind.
func upgrade_price(kind: String) -> int:
	return PlotUpgrades.price(kind, _upgrades, _state)


## True when this counter sells the upgrade and the player can buy it now.
func can_upgrade(kind: String) -> bool:
	return _upgrades != null and PlotUpgrades.can_buy(_state, kind, _upgrades)


## How many more steps of the upgrade the run may buy.
func upgrades_left(kind: String) -> int:
	if _upgrades == null:
		return 0
	return PlotUpgrades.limit(kind, _upgrades) - PlotUpgrades.bought(_state, kind)
