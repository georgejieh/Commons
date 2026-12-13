# ADR 0038: Plot swaps last one round

- Status: Accepted (2026-11-24). Supersedes the card-identity choice of [ADR 0014](0014-plot-card-identity.md) and keeps its kitty rule.

## Context

[ADR 0014](0014-plot-card-identity.md) made a swap permanent: the deck card swapped out of the hand was reissued as a plot card, and the plot card swapped in was gone once its round ended. Players read that as a bug, because the private plot is meant to be a standing bench of the player's own cards, outside the shared deck, where deckbuilding happens. Under that rule a good plot card bought at the black market could be lost for a 3 the deal happened to give.

## Decision

A swap lasts one round, and the plot itself is never changed by a swap. The plot card comes into the hand for the round and is back in the plot when the round ends, played or not. The deck card it replaced sits the round out and is dealt with the next round's fresh deck.

- **The swap.** `PlotSwap.apply` (`core/run/plot_swap.gd`) puts a copy of each chosen plot card into the hand, under the plot card's own ID (1000 and up) and with its marks, through `RoundState.exchange`. The hand card it replaces is dropped from the round. Nothing is reissued.
- **Kitty.** The swap runs after the landlord takes the kitty, and a kitty card may be swapped out. It also leaves the public kitty, as a card moved by `RoundContext.trade` does, so no seat is told the landlord still holds it.
- **Identity.** An ID names one physical card for the whole run. A plot card in the hand is that same card for one round: within a round every held or played ID is different, and the deck's 54 IDs never meet a plot ID. `RunState.next_plot_id` grows only when a card is made for the plot (the black market's stall, an envelope, a household or an heirloom).
- **The card that sits out** is not in that round. Its saved marks stay in `CardMarks`, so it is dealt the next round with them. Under Unplanned Economy, `DeckOrder.gather` puts any deck card the round lacked at the end of the order and leaves plot cards out.
- **Marks made during the round.** The hand holds a copy. A mark made through `CardMarks.stamp` or `CardMarks.make_model` on the copy finds the plot's card by its ID and marks it too, so a plot card marked in the hand comes home with that mark.

## Consequences

- Buying plot cards is no longer a gamble on keeping them. An upgrade for cards that return to the plot after scoring is not needed, since every plot card returns.
- The checkpoint's shape does not change, so no schema change or migration is needed. A save made under ADR 0014 loads, and its reissued cards stay plot cards. A save made mid-Quota replays its commands under this rule; if a later swap in it names a card only ADR 0014 put in the plot, the replay fails and [ADR 0033](0033-saves-across-content-changes.md) resumes the run at its Quota's start.
- Shared Kitchen (a limit on swaps per round) and Plot Seized (no swapping, and one plot card destroyed when it first applies) stay true. Plot Seized acts at the round's start, before the swap, so the card it destroys is never in a hand.
- The plot's capacity and swap-count upgrades stay true, and the swap upgrade's tip says the card comes back. `tip.plot`, `market.plot.tip` and `market.upgrade.swaps.tip` say the card goes back when the round ends.
- Re-education still empties the plot ([ADR 0019](0019-reeducation-setback.md)).
- `tests/integration/test_private_plot.gd` checks that no ID is held or played twice in a round, that the plot is unchanged card for card and mark for mark through two Quotas of swaps, that the set-aside card is dealt again, and that a kitty card swapped out leaves the round and the public kitty. `tests/integration/test_card_marks.gd` checks that a swap moves no mark.
- Rejected: keeping ADR 0014 (a swap changes the plot, and buying a plot card is a gamble), and spending a played plot card (it loses the cards the player most wants to play).
