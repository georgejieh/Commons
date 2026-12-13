# ADR 0042: Deck exchange

- Status: Accepted (2026-11-25)

## Context

The game needs a shop mechanic like the private plot's, but for the communal deck: the player buys cards for it and removes the same number from it. Before this, a deck card's rank and suit followed from its slot ID by arithmetic wherever a card was made, and every bot counted unseen cards against a constant four of each rank and one of each joker. Neither works once the deck's make-up changes.

Alternatives: a list of edits applied over the plain deck wherever a card is made was rejected, because every place that makes a card would need the list and the arithmetic would stay in each. The deck as one keyed structure (slot to card), with a count of it handed to every seat when a round is dealt, was chosen.

## Decision

**The deck.** `Deck` (`core/model/deck.gd`) holds the 54 slots, each with its rank and suit. A new `Deck` is the plain deck, and its constructor is the only place a slot's card follows from its ID. The run holds one, `RunState.deck`, and everything that turns a slot into a card reads it: the deal (`Deck.cards()`), Unplanned Economy's deal (`DeckOrder.deal`), the arrival's authored deals, the desks, the deck sheet (`RunStoreView.deck_cards()`) and the table's lookups by ID (`RunTableView.deck_card()`). Marks stay in `CardMarks` by slot ID. Slot IDs stay 0 to 53 and plot IDs 1000 and up, so an ID names one card for the whole run ([ADR 0014](0014-plot-card-identity.md), [ADR 0038](0038-plot-swaps-last-one-round.md)).

**Saving.** The save holds only the slots whose card differs from the plain deck, each with its rank and suit, so an unchanged deck saves as nothing. Jokers are never saved, since no exchange touches them. The schema change is covered by `RunRecordMigrations` (`migrate_from_18` gives an older checkpoint the plain deck).

**The count each seat is given.** The dealer counts the cards it deals by rank into `DealResult.deck_counts`. `RoundState` hands that count to every `SeatView`, and `UnseenCards` counts unseen cards as that count less the seat's own hand and every card played. Expert's sampled worlds and rollouts, Hard's controls and threat reading, and the hint all count from it. A bot never reads the run's deck, so it knows the deck the table was dealt and nothing the run changes afterwards.

**A plot swap.** Only the player knows which card was set aside and which came in ([ADR 0038](0038-plot-swaps-last-one-round.md)), so `RoundState.exchange` changes only the player's own count. A villager counts the set-aside card as unseen and cannot know of the plot card. The rule is the same for every seat: it counts unseen cards against what it knows the round holds.

**Marks made in a round.** A mark changes a card's marks, not its rank, so no count changes. The next deal builds the slot's card from the deck and puts the saved mark back on it ([ADR 0041](0041-marks-on-deck-cards.md)).

**Limits** (data).
- `RunParams.deck_rank_most` (`data/run/default_run.tres`) is the most cards of one rank. A rank at it is not offered and a card of it is refused. Together with the private plot's most, a hand holds at most 14 of one rank, which the four-bit-per-rank `CountKey` can hold. `tests/integration/test_deck_exchange.gd` fails if a change breaks that. `HandDecomposer` gives its wild-card budget five bits, since two wild ranks at the most copies can put sixteen wild cards in one hand.
- No joker is offered or may leave, so the Rocket stays possible and the deck never holds a third joker.
- A rank may be emptied: no Straight can then start at 3, every seat counts none unseen, and Mass Line never makes wild a rank the deck holds no card of (`RunWild.add`).
- Five or more copies form what a fifth copy from the plot already formed ([ADR 0029](0029-wild-ranks.md)): without Industrialization four are a Bomb and five or more are no single play; with it all of them are one Bomb. `tests/unit/test_many_copies.gd` covers the classifier, the generator and the decomposer.

**The stall.** The state store has a stall of cards for the deck (`DeckStall`, beside `PlotStall`; both use `CardOffers` with a `CardStallParams`, `data/run/deck_stall.tres` and `data/run/plot_stall.tres`). Each visit it offers cards of ranks the deck has room for, drawn on its own stream (`deck_stall:<visit>`) so no other draw moves and a replay draws the same offers. Some offers carry an enhancement ([ADR 0041](0041-marks-on-deck-cards.md)); none carries the player's stamp. Price is by rank, plus a surcharge for an enhancement, under any raise the books made. The arrival has no stall. A purchase is the shop command `deck_card` with the offer's slot and the deck slot it takes out, through `RunLoop.player_deck_card`, and it is in the command record. Refusals: closed, no such offer, sold, rank at its most, too poor, no such deck card, joker.

**The envelope.** The state store also sells a Requisition envelope (`data/modifiers/envelopes/deck_envelope.tres`) that opens to deck cards, some carrying an enhancement (`EnvelopeDef.Content.DECK_CARD` and `MARKED_DECK_CARD`). Keeping one is the envelope pick with the deck slot it takes out (`envelope_pick` with `out`). A pick of a deck card without one is refused and the envelope stays open, so backing out of the choice never loses the purchase or leaves the deck at 53 or 55 cards.

## Consequences

- A villager dealt an incoming card plays it like any other, and an enhancement on it scores for whoever scores it.
- The state store's envelope offer is drawn from three kinds, so the balance harness's runs differ from the first visit.
- The new stall and envelope join the content stamp of [ADR 0033](0033-saves-across-content-changes.md), so an older save resumes at its checkpoint.
- Tests and tools that need a plain card write `Deck.new().card(slot)`.
