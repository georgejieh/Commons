# ADR 0047: A round has stakes, and a caught lie costs the share

- Status: Accepted, 2026-12-09. The design lead's decisions for P5.2g, standing in for the owner, who judges by playing the next build; the rounding, the events and what the table says are the agent's. Every number here is a starting value in data, to be tuned with the balance harness ([ADR 0027](0027-balance-harness.md)).
- Scope: what a round's loser gives its winner, what a caught lie costs at the split, the two run events they add, and what the table, the Rules booklet and the arrival say about them.

## Why this needs a decision

The owner played the build and asked two things.

On winning: "either we win or lose a round we seem to get points either way, so the only benefit of winning a round is that because you can play all your cards so you theoretically have a higher score ... I think there either need to be more of a reward or more of a punishment to losing a round."

On the audit: "what is the actual punishment for being caught by an audit? I know score doesnt do anything to NPCs, but there should be some type of punishment for NPCs that are caught asking for more than they deserve."

Both were true of the code. Every play scored as it was played, and at the round's end `RoundTotals` multiplied each seat's sum by 1.5 for the seat that went out first and by 2 more for the winning side of a Spring or anti-spring; a losing side kept everything it scored. At the split a caught lie had its need set back to the true need and was paid on that, so a liar who was caught lost only the excess it asked for. The player also took the `caught_lie` row (Denunciation +3), and a villager's hidden counter took the same +3, which the player never sees act.

## Decision 1: the losing side pays a share

Once a round's own multipliers are in, and before any Cadre, Campaign or debuff reads or changes the totals, the losing side gives the side that won `loser_pays_percent` of what it scored that round (`ScoreParams`, `data/scoring/default_scoring.tres`), 33 to start.

- **The landlord wins: rent.** Each peasant's total falls by its share, and the landlord's rises by the sum.
- **The peasants win: a seizure.** The landlord's total falls by its share, and the peasants' totals rise by half of it each, so all of it reaches the Commons pool.
- **Rounding.** Each share is the percent of a total of zero or more, rounded down to a whole point; a negative total gives nothing and is not made more negative. A seizure's odd point goes to the lower peasant seat, as the split's remainder goes by seat order. The points moved are whole, so the pool, which takes each peasant's total rounded down, gets all of a seizure. The three totals keep their sum to the float's own precision. It is deterministic and draws nothing.
- **Where.** `RoundTotals.stakes`, called by `RoundSettlement.bank` right after `RoundTotals.totals`. A round with no winner moves nothing.
- **Logged.** `RunEvent.Type.STAKES_PAID`, once a round when anything moved: seat is the landlord, value 1 for rent and 0 for a seizure, amount what moved. It is added at the end of the enum, and run events are never saved: a save is a checkpoint and the player's commands, replayed (ADR 0030, ADR 0037). A save from before this change loads; resumed inside a Set, it replays its commands under the new rule, as ADR 0020's scoring change did, and if the stakes change how the Set goes (a Quota met a round sooner) a command it holds no longer fits and the save resumes from its checkpoint instead. No schema change.

**What reads the totals after it.**

| Reader | A won round | A lost round |
| --- | --- | --- |
| Gleaners, Model Commune (`RunCadres.scale_commons`) | They fire only on a peasants' win, so they grow a Commons that already holds the landlord's seized share: the seizure is multiplied with the rest. | They do not fire. |
| Overfulfillment (`RunCampaigns.settle`) | The landlord's total with its rent in is multiplied by `win_times`. | The landlord's total with its share already seized is voided; the seized share stays the peasants'. |
| Overtime (`BankCut`) | Nothing. | The player's bank after the stakes is voided: as landlord, what the seizure left; as a peasant, their share of the smaller pool. |
| Grain Tax (`BankCut`) | Its percent of the bank with the rent in. | Its percent of the bank with the share out. |

None of them counts the stakes twice. One reads differently: the Gleaners and Model Commune now multiply the seizure too, so a peasants' win under them is worth more than the rule alone. That is the Cadres doing what they say ("the round's Commons"), and is left as it is.

**At the table.** The round's close says it in the one line under the result, on the callout that already tells who won: "The landlord wins and takes {amount} in rent from the peasants", or "The peasants win and seize {amount} from the landlord". The ledger writes it as a row of its own under the plays, a name line and a sum line as a play has: "Rent · Peasants" over "{amount} to the landlord", or "Seized · Landlord" over "{amount} to the Commons". The rule above it is as heavy as the one closing the totals, so it reads as a transfer and not a play (`LedgerRules.transfer_rules`). The eighteenth render had it as "Seized from the landlord" over "= 135", which broke across three lines and read as one more play. Its totals are the banked ones, so the landlord's row and the Commons pool move by the row's amount. The Rules booklet's "How a round goes" says the rule with the percent from data, and the Landlord and Commons glossary entries and the arrival's step 17 say it in their words. The role strip names only the role and where the score goes, and the arrival's step 10 only the claim: one idea each, and the longer lines did not fit their places at every text size.

**The kitty's cards in the hand.** The landlord's Ledger doubles the kitty's cards (`landlords_ledger`), so the player must be able to tell them in the hand without looking for them. Each carries a slip of the landlord's ledger paper tucked behind it, about 20 px wide and standing 12 to 14 px above the card's top edge at its left, where no card of the fan covers anything (`KittySlip`): the three slips are the only things standing above the hand's top line. It is the ledger's stock with its red margin rule, its top torn on the skew, with a dark keyline and a short shadow; no vermilion fill and no gold, which are signals of their own. Against the poster's yellow sky behind the hand the paper alone stands about 1:1, so the keyline carries it there (about 9:1, 164 grey levels darker); against the poster's red and its fields the paper itself stands 2.4 to 3.5:1 and the keyline 2.7 to 4:1; against a neighbour's card the paper is 34 grey levels darker and the keyline 13:1. The slip turns with its card, rises with it when picked and lands with it on the pile; a resumed round marks the cards again. The twentieth render's turned-down corner, a 14 px fold, read as a speck or a sticker: cream folded over cream has nothing to show by.

## Decision 2: a caught liar gets nothing from that split

When the audit catches a claim above the true need, that claim is paid nothing from this split: its need is 0, and the pool is shared among the claims left standing by their needs. The player and villagers alike.

- **Everyone caught.** Nobody is paid and the brigade takes the pool. The split logs `RunEvent.Type.COMMONS_FORFEITED`, value the pool lost, and the audit slip's title says the brigade took it. It counts as a Commons shortfall (`commons_shortfall`, Famine +3): until now that row meant the pool fell short of the needs that stood, and when every claim is caught none stands and nobody is fed from the Commons, which is the same harm. The player's `caught_lie` row comes on top when the player was one of them.
- **Unchanged.** The player still takes the `caught_lie` row. The corruption counted at a Quota's close reads the claims and the audits, not the shares, so it counts as before. A villager's own Denunciation takes the same +3 as before. A villager's choice to lie (`Bot.declare_need`, the honesty bands) is as it was.
- **What a villager now loses.** A caught villager's share is nothing, so its household is not fed that round: the Set's summary counts no feeding for it, so it is remembered as unfed, and when a Quota ends with Famine in its high band, the seated household fed least at the split that Quota is the one that starves (ADR 0025). That is the punishment the owner asked for, and the player can see it.
- **At the table.** The audit slip already shows each claim's verdict and what it paid; a caught claim now shows its stamp and +0, and the other claim the whole pool. The need panel's line for a claim above the fair half says a caught lie is paid nothing, and so does the Audit entry, which the Rules booklet now prints among its words. The arrival's audit is honest and unchanged.

## Considered and not taken

- **A flat cut of a lost round's score, with nothing going to the winner.** It lowers every total and leaves the other side's score mattering no more than before: a won round is still worth only what the winner played. Moving the share to the winner makes the gap between winning and losing twice the share.
- **A larger first-out multiplier.** It rewards the one seat that went out, not the side, and a peasant whose teammate went out gains nothing from it.
- **Paying the caught liar on the true need.** What the code did. A lie cost only its excess and the Denunciation row, so a liar risked little: caught, it was paid what an honest claim is paid. A villager's caught lie cost it nothing the player could see.
- **Paying the caught liar's share to the brigade even when the other claim stands.** It punishes the honest claimant for the liar's lie; the pool belongs to the village.

## Consequences

- A won round is worth more than a lost one by twice the share of the loser's total, whichever side the player is on. As landlord the seat is riskier and richer; as a peasant a won round fills the Commons with the landlord's share.
- Lying is dearer: a caught lie costs the whole share as well as Denunciation. A player who over-claims while one face of six audits expects to lose a sixth of a share each round they lie.
- The bots are not changed. Hard plays to go out in the fewest plays and Expert's search scores a sampled world 1 for its side's win and 0 for a loss; neither reads score, so both already play to win, and the stakes make winning what the score rewards. What neither weighs is how much a round is worth: a Spring or a large rent counts the same as a narrow win. The smallest honest change, not made here, is to weight Expert's rollout by the side's banked total after the stakes in place of 1 and 0, and to raise the bid bars a loss now costs more against.
- The balance harness must still show mixed above private above collective above zero. Collective never takes the seat, so every round it plays as a peasant: it loses a share of each lost round and gains the landlord's share of each won one, and its claims are honest, so the audit never costs it. Private claims the most the panel allows, so each audit that catches it now pays it nothing: Decision 2 lowers private most. Mixed lies by half only while one face audits, so it loses a whole share about one claim in six where it lied. Expected: private falls, mixed falls a little, collective moves with how often the peasants win. If the order breaks, `loser_pays_percent` is the first number to turn.
- `tests/unit/test_round_stakes.gd`, `tests/integration/test_round_stakes_run.gd`, `tests/integration/test_stakes_before_hooks.gd`, `tests/unit/test_caught_split.gd`, `tests/integration/test_caught_lies_run.gd` and `tests/integration/test_round_stakes_ui.gd` hold both rules, the readers after them, a resumed save and the table's words; `tests/integration/test_kitty_marks.gd` holds the kitty's slips to the cards the Ledger doubles and shows each whole in the twenty-card hand at every text size in both windows.
