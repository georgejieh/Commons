class_name ShopParams
extends Resource
## One counter's numbers: the state store's or the black market's.

## Cadres offered per visit.
@export var slots: int = 3
## Directives offered per visit, beside the Cadres.
@export var directive_slots: int = 0
## Cadres the player can hold at once, before any Reform. The player has one limit, so only the
## state store's value is read, through `RunReforms`.
@export var cadre_slots: int = 5
## Campaigns offered per visit from this counter's pool.
@export var campaign_offers: int = 0
## Campaigns the player can hold at once, before any Reform; read like `cadre_slots`.
@export var campaign_slots: int = 2
## Reforms offered per visit.
@export var reform_offers: int = 0
## Envelopes offered per visit.
@export var envelope_offers: int = 0
## The kinds of envelope this counter sells, drawn evenly from those with something to show.
@export var envelopes: Array[EnvelopeDef] = []
## Coupons for the first reroll.
@export var reroll_base: int = 2
## Coupons each later reroll adds.
@export var reroll_step: int = 1
## Weight of each rarity, common first, when drawing stock.
@export var rarity_weights: Array[int] = [60, 30, 10]
## What an item costs here, as a percent of its listed cost, rounded up.
@export var price_percent: int = 100
## How many of one item this counter sells in a run. 0 means no limit.
@export var stock_per_item: int = 0
## What this counter pays for a held Cadre or Campaign sold back, as a percent of the item's
## current price here, rounded down, never under one coupon.
@export var sell_percent: int = 50
## What the counter's desk charges, in coupons, to mark a deck card of the player's choice,
## before any raise from the books. 0 means the counter has no desk.
@export var desk_price: int = 0
## Whether the desk stamps the card as the player's instead of giving it an enhancement.
@export var desk_stamps: bool = false
