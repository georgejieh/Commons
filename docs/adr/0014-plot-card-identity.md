# ADR 0014: Plot cards across rounds

- Status: Accepted (2026-11-05). Revised 2026-11-24: the card-identity choice is superseded by [ADR 0038](0038-plot-swaps-last-one-round.md); the kitty rule stands.

## Context

Each round deals a fresh 54-card deck with IDs 0 to 53. A plot swap moves a deck card into the private plot. In the next round the fresh deck holds the same ID again, which breaks the rule that card IDs are unique within a run. The duplicate can be dealt to any seat while the plot still holds the original, so a swap either brings a duplicate into play or `Hand.add()` refuses it and a card disappears.

A second problem: the swap step ran on the 17 dealt cards before the round added the kitty, so a landlord could not swap a kitty card.

## Decision

- **Identity.** A card swapped between the plot and a hand keeps one ID for the whole run. Plot cards have IDs from `CardInstance.FIRST_PLOT_ID` (1000) up, issued from `RunState.next_plot_id`, so they never meet the deck's 54 IDs. [ADR 0038](0038-plot-swaps-last-one-round.md) makes a swap last one round, so the plot itself never changes.
- **Kitty.** The swap runs after the landlord takes the kitty, so the landlord may swap a kitty card. The kitty is already revealed to the table by then. `RunLoop._begin_play` creates the round with the kitty taken before the swap, and `RoundState.exchange` trades cards in the seat's hand before the first play.

## Consequences

- Unique IDs hold across rounds without a custom deal rule.
- `tests/integration/test_private_plot.gd` checks ID uniqueness across rounds and kitty swaps.
- Rejected: removing swapped deck cards from a run-owned deck, which needs a deal rule for fewer than 54 cards.
- Rejected: reissuing a swapped deck card as a new plot card (this was the first choice; ADR 0038 replaced it because it made plot cards lost by a swap).
