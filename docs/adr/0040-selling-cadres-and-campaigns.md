# ADR 0040: Selling Cadres and Campaigns

- Status: Accepted (2026-11-24)

## Context

A Cadre left the board only through a boss's purge or reeducation, and a Campaign only by being used. A full board made every later Cadre on the counter show "No room" for the rest of the run, so a build could not change course. Players need to swap Cadres to try different combos, not to get coupons back.

## Decision

**Where and when.** The player may sell any Cadre or Campaign they hold, at either shop (the state store or the black market), any number of times a visit. Nothing is sold at the table, because the modifier stack changes only between rounds. While an envelope is open a sale is refused like any other shop command.

**What a sale pays.** Half the item's present price at that counter, rounded down, never less than one coupon. The present price is the item's listed cost at the counter's `price_percent`, rounded up, under any raise the books made ([ADR 0022](0022-the-file-and-unofficial-builds.md)). The share is `ShopParams.sell_percent`, set in `data/run/default_shop.tres` and `data/run/black_market.tres`. The black market pays more for the same item because it asks more, but each counter pays less than it asks, so buying and selling never makes coupons.

**What a sale does.**
- The item leaves for good. A Cadre's saved memo and counters go with it (`CadreMemos.keep_only`), so buying it again starts fresh.
- Nothing its purchase changed is given back. The Resentment a black-market purchase added stays, and a sale changes no meter. A private Cadre that is sold stops counting toward the Resentment that held private Cadres add at a Quota's end.
- The place is free at once, so a Buy button that said "No room" offers the item in the same visit.
- Neither counter offers a sold item again that visit, through any reroll (`RunShop.withheld`, `CampaignCounter.withheld`, cleared when the next visit opens). The state store sells each Cadre once a run (`stock_per_item`); a sale counts that purchase back, so the store may stock it again from the next visit.
- The household's starting Cadre sells like any other. Shop rules are read again after a sale, so a Cadre such as Back Door stops giving its free reroll at once.

**Bound Cadres.** A Cadre that a debuff or boss holds cannot be sold, and its Sell ticket says "Held back". The check reads `RunDebuffs.confiscated_ids()`. No current effect holds a Cadre at the shops (Confiscation's Cadres return at the round's end), so the check guards a future twist.

**Core.** `RunShop.sell` and `CampaignCounter.sell` have their own refusals (`NOT_HELD`, `CADRE_BOUND`) and sit behind `RunLoop.player_sell_cadre` and `player_sell_campaign`, which go through `_shop_command` like a purchase. Each logs `CADRE_SOLD` or `CAMPAIGN_SOLD` with the coupons paid. `ShopDesk.sale` tells a screen what a held item fetches at that counter, or 0 when it cannot be sold. `RunController.sell_cadre` and `sell_campaign` are the only way in from the UI.

**Saves.** A sale is a recorded command (`sell_cadre` or `sell_campaign`, with the index and the counter) that a save from inside the shop replays like a purchase. No field is added to the run's state, so every older save loads ([ADR 0033](0033-saves-across-content-changes.md)).

**Interface.** The player's Cadres are on the shop's board and their Campaigns in its tray, in both shops. Hovering or focusing a held item shows a Sell ticket naming the payout ("Sell · 2"). The first press changes it to "Sell for 2?" and the second sells. Leaving the item resets the ticket. There is no dialog and no undo. Enter or the gamepad's accept presses the ticket. The board sits away from every Buy button. A sale counts the coupons up and animates the freed place (`UiMotion`); reduced motion shows the result at once.

The balance harness does not sell ([ADR 0027](0027-balance-harness.md)).

## Consequences

- A full board is no longer a dead end: a Cadre can be traded for one on the counter in the same visit.
- Selling and buying back the same Cadre loses half its price each time.
- A future debuff or boss that holds a Cadre across a shop visit is refused a sale with a reason, with no more code.
- Rejected: a full refund (every purchase would be free to undo); one price per kind and rarity (items carry their own costs); selling at the table (the stack would change mid-round); a confirmation dialog (two presses on one ticket are as deliberate); a Sell button always shown under every item (it crowds the board).
