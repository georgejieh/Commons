# ADR 0047: A round has stakes, and a caught lie costs the share

- Status: Accepted (2026-12-09)

## Context

Winning a round gave little. Every play scored as it was played, and at the round's end `RoundTotals` multiplied the first-out seat's sum by 1.5 and the winning side of a Spring or anti-spring by 2 more. A losing side kept everything it scored, so the main benefit of winning was being able to play all your cards.

A caught lie had little cost either. At the split a caught claim was reset to the true need and paid on that, so the liar lost only the excess. The player took the `caught_lie` row (Denunciation +3), and a villager's hidden counter took the same +3, which the player never sees act. Villagers needed a visible penalty for over-claiming.

All numbers here are starting values in data, tuned with the balance harness ([ADR 0027](0027-balance-harness.md)).

## Decision

### 1. The losing side pays a share

After a round's own multipliers and before any Cadre, Campaign or debuff reads or changes the totals, the losing side gives the winning side `loser_pays_percent` of what it scored that round (`ScoreParams`, `data/scoring/default_scoring.tres`).

- **The landlord wins: rent.** Each peasant's total falls by its share and the landlord's rises by the sum.
- **The peasants win: a seizure.** The landlord's total falls by its share and the peasants' totals rise by half of it each, so all of it reaches the Commons pool.
- **Rounding.** Each share is the percent of a total of zero or more, rounded down to a whole point. A negative total gives nothing and is not made more negative. A seizure's odd point goes to the lower peasant seat. The result is deterministic and draws no random numbers.
- **Where.** `RoundTotals.stakes`, called by `RoundSettlement.bank` right after `RoundTotals.totals`. A round with no winner moves nothing.
- **Logged.** `RunEvent.Type.STAKES_PAID`, once a round when anything moved: seat is the landlord, value 1 for rent and 0 for a seizure, amount what moved. Run events are not saved; a save is a checkpoint plus the player's commands, replayed ([ADR 0030](0030-searched-decisions.md), [ADR 0037](0037-stability.md)). If the stakes change how a Set goes, an older save's command that no longer fits resumes from its checkpoint. No schema change.

**What reads the totals afterwards.** None of them counts the stakes twice.

| Reader | A won round | A lost round |
| --- | --- | --- |
| Gleaners, Model Commune (`RunCadres.scale_commons`) | Fire only on a peasants' win, so they multiply a Commons that already holds the seized share | Do not fire |
| Overfulfillment (`RunCampaigns.settle`) | The landlord's total with its rent is multiplied by `win_times` | The landlord's total with its share already seized is voided; the seized share stays the peasants' |
| Overtime (`BankCut`) | Nothing | The player's bank after the stakes is voided |
| Grain Tax (`BankCut`) | Its percent of the bank with the rent in | Its percent of the bank with the share out |

**At the table.** The round's close names the transfer in one line under the result, from the player's side: as landlord, "You take {amount} in rent from the peasants" or "The peasants seize {amount} from you"; as a peasant, the landlord takes rent from "you and {name}" or "you and {name}" seize from the landlord. The ledger writes it as a row of its own under the plays, with a heavier rule above so it reads as a transfer and not a play (`LedgerRules.transfer_rules`). The Rules booklet's "How a round goes" states the rule with the percent read from data. The role strip and the arrival's claim step stay at one idea each, because longer lines do not fit at every text size.

**The kitty's cards in the hand.** The landlord's Ledger (`landlords_ledger`) doubles the kitty's cards, so each shows a tab of the ledger's oxblood cover cloth behind it with the word KITTY (`KittyTab`, `DeskTop.ledger_cover`). The tab stands above the card's top edge at its left, is never wider than the fan's pitch in the twenty-card hand less 2 px so two adjacent kitty cards each show their whole word, and grows with the text size only as far as that bound allows. It has contrast against the sky behind the hand and its word against the cloth at every stage, in grayscale as in colour. It turns, rises and lands with its card, and a resumed round marks the cards again.

### 2. A caught liar gets nothing from that split

When the audit catches a claim above the true need, that claim is paid nothing from this split: its need is 0, and the pool is shared among the claims left standing by their needs. This applies to the player and villagers alike (`RoundBanking`).

- **Everyone caught.** Nobody is paid and the brigade takes the pool. The split logs `RunEvent.Type.COMMONS_FORFEITED` with the pool lost, and the audit slip's title says the brigade took it. It counts as a Commons shortfall (`commons_shortfall`, Famine +3): with no claim standing, nobody is fed from the Commons, which is the same harm as a pool that falls short.
- **Unchanged.** The player still takes the `caught_lie` row. The corruption counted at a Quota's close reads claims and audits, not shares. A villager's Denunciation takes the same +3. A villager's choice to lie (`Bot.declare_need`, the honesty bands) is as before.
- **What a villager loses.** A caught villager's share is nothing, so its household is not fed that round. The Set's summary counts no feeding for it, and when a Quota ends with Famine in its high band, the seated household fed least at the split that Quota is the one that starves ([ADR 0025](0025-meta-progression.md)). The player can see this.
- **At the table.** The audit slip shows each claim's verdict and what it paid (a caught claim shows its stamp and +0). The need panel's line for a claim above the fair half, and the Audit entry in the Rules booklet, say a caught lie is paid nothing. The arrival's audit is honest and unchanged.

## Consequences

- A won round is worth more than a lost one by twice the share of the loser's total, whichever side the player is on. As landlord the seat is riskier and richer; as a peasant a won round fills the Commons with the landlord's share.
- Lying is dearer: a caught lie costs the whole share as well as Denunciation.
- The bots are unchanged. Hard plays to go out in the fewest plays and Expert's search scores a sampled world 1 for its side's win and 0 for a loss, so both already play to win. Neither weighs how much a round is worth. Weighting Expert's rollout by the side's banked total after the stakes is a possible later change.
- The balance harness must still show mixed above private above collective above zero. Private claims the most the panel allows, so each audit that catches it pays nothing and it falls most. If the order breaks, `loser_pays_percent` is the first number to turn.
- Rejected: a flat cut of a lost round's score with nothing to the winner (a won round stays worth only what the winner played); a larger first-out multiplier (it rewards one seat, not the side); paying a caught liar on the true need (the previous behaviour, which cost a liar little); giving a caught liar's share to the brigade while another claim stands (it punishes the honest claimant, and the pool belongs to the village).
- Tests: `tests/unit/test_round_stakes.gd`, `tests/integration/test_round_stakes_run.gd`, `tests/integration/test_stakes_before_hooks.gd`, `tests/unit/test_caught_split.gd`, `tests/integration/test_caught_lies_run.gd`, `tests/integration/test_round_stakes_ui.gd`, `tests/integration/test_kitty_marks.gd`.
