# ADR 0027: The balance harness and its three players

- Status: Accepted (2026-11-15). Revised 2026-11-25: the strategies also buy the deck stall and the marking desks.

## Context

The game's thesis is that the middle path between collective and private play is the only one that lasts. Balancing it needs a headless simulator whose bot player follows named strategies, and a target: mixed survives more often than private, private more often than collective, and collective more than never. A run holds many decisions besides card play (the landlord seat, the Need to claim, two shops, Campaigns, envelopes, the plot), so the ordering only means something if each strategy's choices are written down.

## Decision

`tools/balance.gd` plays full runs through the game's own start path, with no window and no profile: eight Years, the village roster, base stake, Poor Peasants, every unlock tier open, and every rule of a real run. The Hard bot plays the cards in all three strategies, so they differ only in the choices below. Strategies are `BalanceCollective`, `BalancePrivate` and `BalanceMixed` in `tools/`. Their numbers (coupons kept back, Resentment limit, over-claim) are in `tools/balance_params.tres`; the defaults are in `tools/balance_params.gd`.

| Choice | Collective | Private | Mixed |
| --- | --- | --- | --- |
| Landlord seat | Never calls or grabs | Calls when the bot would, grabs a held seat when the bot would call | Calls when the bot would; never grabs |
| Need | Claims the true need | Claims the most the panel allows | True need, or 50% more while at most one face of the audit die audits |
| State store | Cheapest Directive it can afford, once; then the dearest Cadre, else a Reform, else an envelope, else a Campaign | Cheapest Directive, once, and nothing else | Directive as collective, then the same order |
| Black market | Never | Dearest Cadre, then marking desk stamp, Parcel, plot card, plot upgrades | One purchase a visit, the dearest affordable, while Resentment is under 40 |
| Deck stall and state store desk | Last, after a Campaign | Never | As collective |
| Rerolls | Never | Once a visit if nothing was affordable | Never |
| Envelopes | Keeps the first item it can take | Same | Same |
| Campaigns | Uses each when its rule allows, except Anonymous Letter and Seizure Notice | Uses each when its rule allows | As collective |
| Plot swap | None | Swaps its lowest hand cards for its highest plot cards | Same as private |
| Cadre that needs a rank | The rank it holds most of | Same | Same |

"The bot would" is the Hard bot's own bidding decision for that hand. The Campaigns added by [ADR 0032](0032-second-content-wave.md) are used only when they help (`balance_params.gd`).

Why the numbers are what they are:

- Every strategy buys a Directive each visit, because Directives raise a hand type's Rate and every real player buys them.
- Mixed keeps no coupons back (`kept_back` is 0). Reserved coupons went to a black market where everything costs half as much again, and mixed then held fewer Cadres than collective.

The deck's goods ([ADR 0042](0042-deck-exchange.md), [ADR 0041](0041-marks-on-deck-cards.md)) follow these rules:

- The deck stall and the state store's desk are collective goods: they change the deck every seat is dealt from. The black market's desk is private: its stamp scores for the player alone and costs the `private_purchase` Resentment.
- A strategy is offered only stall cards that rank above the deck's weakest card; it takes the dearest affordable, the first on the shelf on a tie, and the card replaces the deck's weakest.
- A desk marks the highest-ranked deck card that has no mark of that desk's kind; the lowest slot wins a tie.
- None of this draws random numbers, so a seed plays the same run each time.

## Report

For each strategy over the same seeds, the harness writes to `reports/`: `balance_runs.csv` (a row per run), `balance_quotas.csv` (per Quota, in order: runs that reached it, share that met it, median score against target) and `balance.md`. The summary gives:

- Survival of the eighth Year, each ending's share, deaths by meter and Year, the mean Year reached and the share of Quotas met.
- Mean coupons, final Famine, Denunciation and Resentment, villagers who starved, and coupons spent on deck cards and at the desks.

Any illegal action, refused command or script error fails the run.

## How the target is read

"Mixed > private > collective > 0" is judged on survival of the eighth Year. It holds only when the lower end of one strategy's 90% interval clears the upper end of the next (`tools/balance_verdict.gd`). The report states how many seeds it stands on. `--check` exits 1 when the ordering fails.

The nightly workflow (`.github/workflows/nightly.yml`) runs the harness on a job of its own for 300 minutes, with Expert villagers sampling 12 deals, and fails when the ordering does not hold. A hosted runner cannot finish 300 seeds a strategy in the time a job may take, so the run takes as many seeds as the budget gives. The narrowest gap, private over collective, needs about 150 seeds to hold on most nights.

## Consequences

- When the ordering fails, the numbers move, not the strategies. In order of reach: Quota targets and their growth, meter sources, shop prices and rewards, then single dominant items.
- Tuning the numbers alone did not produce the ordering. It also needed the Famine cost for Quotas in a row without the landlord's seat ([ADR 0031](0031-the-unheld-seat.md)).
- Starting a run with no profile and every tier open is an explicit option of the start path.
- A run is about 24 Quotas of Hard-bot play, so the harness takes a time budget (`--minutes`) and reports how many seeds it finished. Expert villagers search with no deadline here ([ADR 0030](0030-searched-decisions.md)), so `--expert-samples N` lowers how many deals they sample, and the report says so.
- The strategies are code in `tools/`, never in the game, so no shipped build can play itself.
