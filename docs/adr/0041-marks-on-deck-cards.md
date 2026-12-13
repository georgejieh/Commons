# ADR 0041: Marks on deck cards

- Status: Accepted (2026-11-24)

## Context

A deck card could carry one enhancement (Model) and the player's stamp ([ADR 0021](0021-starter-content-set.md)). Two Campaigns gave them, used on cards in hand, and nothing showed what the deck held. The game needed more ways to change the deck itself, and a place to see the result.

Alternatives: Cadres that act on cards of a rank or suit were rejected because they change scoring through the board, not the deck. Marks on single deck cards for the rest of the run, given by Campaigns and a desk in each shop and shown on a deck sheet, were chosen.

## Decision

**Rules for every mark.**
- A mark stays on the card in the communal deck for the rest of the run and goes wherever the deal sends it, into a villager's hand as readily as the player's.
- A mark is a scoring effect, so it works for whoever scores the card ([ADR 0039](0039-cadres-work-for-the-household.md)).
- A card holds one enhancement; a new one replaces the old, and the player is told first. It may also carry the player's stamp.
- Marks never change what may be played or what beats what. A kicker scores nothing, so a mark on a kicker does nothing.

**Four enhancements.** The numbers are in `ScoreParams` (`data/scoring/default_scoring.tres`).

| Enhancement | ID | Effect |
| --- | --- | --- |
| Model | `model` | Scores its printed Grain at a percent |
| Sheaf | `sheaf` | Scores a flat amount of Grain more; best on low cards |
| Pennant | `pennant` | The play that scores the card gains Zeal |
| Surplus | `surplus` | Pays coupons when the player scores it, up to a most per round; a villager who scores it is paid nothing |

**Scoring.** `Scorer.marked_grain` gives a scored card's Grain before any hook. Each scored Pennant card adds its Zeal before the play hooks run, so a hook's additive Zeal adds to it and a multiplier multiplies the sum. Each scored Surplus card is listed on the `ScoreBreakdown`, and `RunLoop` pays the player's through `SurplusPay`, which counts what it paid since the deal. The count is not saved, because a save replays the round's plays, which pay the same.

**The trail.** Each mark is a step on its card (`ScoreStep.Source.MARK`, with the enhancement as `source_id`). Surplus coupons are steps of the `COUPONS` figure after the whole score, which is not part of the score. At the table the card flashes on the pile and its tag names the effect.

**Card face.** `CardMark` (`ui/cards/card_mark.gd`) draws each mark in code, each in its own shape so they tell apart in grayscale and at hand size: a rosette with two tails (Model), an ear of wheat (Sheaf), a pennant on a staff (Pennant) and a perforated coupon (Surplus). A card shows one mark at the left edge, and the stamp's chop stays at the foot. Every view that draws a card through `CardView` shows them. Each has a keyword (`Keywords.TERMS`) whose text quotes the data's number.

**Campaigns.** `MarkCardsEffect` takes the mark it gives: the stamp or an enhancement. Autumn Gleaning gives Sheaf, Emulation Contest gives Pennant, and Surplus Sale gives Surplus. They join Model Harvest in the state store's pool and use its terms (one or two cards in hand, collective, used on the player's turn; data in `data/modifiers/campaigns/`). A card already carrying the mark is refused. `CARDS_MARKED` logs which mark by `CardInstance.mark_value`: 0 for the stamp, 1 for Model, then Sheaf, Pennant, Surplus.

**Desks.** Each shop has a `MarkDesk` (`core/run/`, one per `RunShop`) that marks one card of the 54 deck cards, chosen by the player, once a visit. Plot cards are not offered.
- The state store's desk offers one enhancement per visit, drawn evenly from the four on its own stream (`mark_desk:<visit>`), so the offer shifts no other draw and a replayed visit draws it again.
- The black market's desk stamps the card as the player's. It is a private purchase and adds `private_purchase` Resentment.
- Both charge `ShopParams.desk_price` (in the two shop data files), under any raise the books made ([ADR 0022](0022-the-file-and-unofficial-builds.md)); the counter's `price_percent` is not applied on top.
- Refusals: no desk (including the arrival), already used this visit, too poor, no such card, card already carrying that mark.
- A use is the shop command `mark_card`, through `RunLoop.player_mark_card` and `RunController.mark_card`. It is in the command record, so a save replays it, and it logs `DECK_CARD_MARKED`. `DeskView` tells a screen what the desk offers, its price and why it would refuse a card.
- `DeskStall` shows the desk as a ticket naming the mark and price. It opens the deck sheet in choosing mode; the sheet's foot says what will change on the card (including the mark it would lose), or why the desk refuses it.

**Deck sheet.** `DeckSheet` (`ui/screens/`) lays out all 54 cards as real faces (`CardView`), one rank per group, each group fanned as the hand is, then the private plot's cards, and a legend counting each mark. `DeckFit` picks the largest scale that fits and never exceeds full size; below `LEAST_SCALE` the sheet scrolls. Hover or keyboard or pad focus names a card's marks in the shared `DetailSlip`. It opens from a Deck button in both shops and from the table's menu (`TableDeck`); nothing at the table plays while it is open. `RunStoreView.deck_cards()` gives the deck as the next deal will find it, with saved marks. The informant's and Peek's views name ranks in words and show no marks.

## Consequences

- A villager dealt a Sheaf or Pennant card scores it. This can cut against the player as landlord.
- The new Campaigns change the content stamp of [ADR 0033](0033-saves-across-content-changes.md), so an older save resumes at its checkpoint. Saved marks map card IDs to enhancement IDs, so no schema changes.
- Named after paper and cloth a brigade office hands out; a five-pointed star and a real flag are on `art/STYLE.md`'s list of things not drawn.
