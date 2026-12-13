# ADR 0032: The second content wave

- Status: Accepted (2026-11-17)

## Context

[ADR 0021](0021-starter-content-set.md) set the first wave of 24 Cadres. A game meant to last many runs needs more: about 40 Cadres, 12 Campaigns and more households, with the balance ordering of [ADR 0027](0027-balance-harness.md) still holding.

Two gaps shaped the choices:

- **Most builds had one Cadre.** Straights had two; Trios, suits and low cards one each; Pair Runs, Airplanes, high cards, Singles and Model cards none.
- **The collective path had nothing that lowers a meter.** The ending that resets corruption, The Commons, needs a peasant's run that ends with Famine and Denunciation below their middle band and Resentment at 10 or less ([ADR 0024](0024-endings.md), [ADR 0018](0018-escalating-corruption.md)). Famine and Resentment could only rise, so the ending was out of reach in the balance runs.

The balance targets stay: mixed above private above collective above zero. The collective tools make The Commons possible for a player who builds for it. They do not make refusing the landlord's seat a winning plan ([ADR 0031](0031-the-unheld-seat.md)).

## Decision

The wave adds 16 Cadres, 3 Campaigns and 2 households, and a sixth unlock tier (5, open after five finished runs). Definitions are in `data/modifiers/` (Cadres), `data/modifiers/campaigns/` and `data/run/households/`; costs, tiers and effect numbers are there. No family or sent-down youth is added, and tier 0 gains nothing.

### Cadres

A collective Cadre is sold at the state store and a private one at the black market ([ADR 0039](0039-cadres-work-for-the-household.md) says whose plays each affects).

| Cadre | Tag | Effect | Tier |
| --- | --- | --- | --- |
| Night School | Collective | Singles and Pairs gain Zeal | 1 |
| Iron and Coal | Collective | Each spade and club scores more Grain | 1 |
| Advanced Cooperative | Collective | Cards ranked J to A score more Grain | 2 |
| Double-Share Plough | Collective | Pair Runs may be 2 pairs long | 2 |
| Open Accounts | Collective | Each round you declare no more than your need as a peasant, Resentment falls 1 | 2 |
| Tractor Station | Collective | Every Airplane gains Zeal | 3 |
| The Gleaners | Collective | When the peasants win, the Commons gains 5% per card left in the landlord's hand | 3 |
| Public Granary | Collective | Each round the peasants win with you among them, Famine falls 1 | 4 |
| Five-Year Plan | Collective | Every play gains Zeal for each Year of the run so far | 4 |
| Back Door | Private | The first reroll of each black market visit is free | 1 |
| Informer's Reward | Private | When an audit catches a villager's lie, you earn 2 coupons | 2 |
| Forged Seal | Private | Your stamped cards add no Resentment when they score | 3 |
| Loudspeaker | Private | Your 2s and jokers played as Singles gain Zeal | 3 |
| Rent Book | Private | Each round you win as landlord adds Zeal to your landlord plays for the run, and Resentment | 4 |
| Grain Speculator | Private | Each step of overfulfilment pays 2 coupons, not 1, and adds 1 more Resentment | 5 |
| Prize Exhibit | Private | Model cards score triple Grain, not double | 5 |

Notes:

- Double-Share Plough lowers the shortest Pair Run from 3 pairs to 2 for every seat, as Shock Brigade does for Straights.
- Public Granary and Open Accounts are the first effects that lower a meter or Resentment. Both stop at 0, and a meter that falls below a band re-arms that band's setback by the margin the meter table already has.
- Open Accounts counts only rounds the player declared as a peasant. A round as landlord counts for nothing. A new hook, `need_settled`, runs after the Commons is split and audited and tells an effect what the player declared and whom the audit caught. Open Accounts and Informer's Reward use it.
- Public Granary's fall is taken before the round is scored, so a Quota's report counts only its own rises.
- Rent Book keeps its count in its own memo, which is saved with it and lost if the Cadre is. It counts the play that empties the landlord's hand.
- Loudspeaker reads printed ranks, so a wild card standing in as a 2 does not count.
- Prize Exhibit triples a low Model card's printed Grain, and Poor Peasants' Association still doubles from Model's double, not from the triple.
- Rarity follows cost: 4 common, 5 uncommon, 6 rare.

### Campaigns

| Campaign | Tag | Sold at | Effect | Tier |
| --- | --- | --- | --- | --- |
| Self-Criticism | Collective | State store | Resentment falls 6, Denunciation rises 2. Use on your turn or in either shop | 1 |
| Relief Grain | Collective | State store | Famine falls 6. Use on your turn or in either shop | 2 |
| False Report | Private | Black market | This Quota's progress rises by 15% of its target, the norm rises one step and Resentment rises 2. Use on your turn | 3 |

- Relief Grain mirrors Grain Loan, which sells Famine for coupons.
- False Report is the same ratchet as beating a Quota, taken on purpose. It raises the norm for later Quotas only, which needs `reported_steps` in the run save. It has nothing to do with the file of [ADR 0022](0022-the-file-and-unofficial-builds.md), which answers figures changed from outside the game.

### Households

A household is a starting position: a Cadre in the first slot and a price on a meter ([ADR 0025](0025-meta-progression.md)).

| Household | Tier | Starts with | Price |
| --- | --- | --- | --- |
| Mutual Aid Team | 2 | Open Accounts | Famine starts at 10 |
| Returned Soldier | 4 | Loudspeaker and 2 coupons | Denunciation starts at 10 |

### Tiers

A run outside the profile opens tiers 0 to 3 only ([ADR 0029](0029-wild-ranks.md)), so the demo and the tutorial meet none of the tier 4 and 5 pieces.

### Art

Each new Cadre has two pictures: the clean one for stage 0 and the last stage's. They are logged in `art/sources/manifest.csv` and follow `art/STYLE.md`. Campaigns are drawn in code. Cadre pictures load on demand through `ArtLibrary.picture_cache`, so a larger pool does not raise texture memory.

## Consequences

- Each effect has a script, a golden test, its strings and a place in the content validation test over the larger pools.
- The balance harness's strategies meet the new pieces in their shops, and its drivers use the two collective Campaigns when they help ([ADR 0027](0027-balance-harness.md)).
- A meter and Resentment can now fall. Band re-arming, the dread on the board and every screen that shows them follow a fall as they follow a rise.
- The collection shows the new pieces locked until their tier. The run save gained `reported_steps`, with a migration.
- The nightly balance run is the evidence that the ordering holds. With the wave in place, The Commons is reached in about 3% of mixed runs and in no collective or private run. Resentment is the last bar for the mixed runs that end as a peasant with both meters low.
- Mixed survives somewhat less often than before the wave, because the larger pool offers the Cadres a build needs less often. It stays well clear of private.
