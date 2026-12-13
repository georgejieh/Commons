# ADR 0043: The Handicap, honesty that falls with Famine, and the Tally Clerk

- Status: Accepted (2026-11-25)

## Context

Three designed features were not yet in the game:

- A boss from the two-player handicap rule: each deal the player starts down some cards (The Handicap).
- Qin, the Survivor, defensive and "dishonest when Famine is high". Qin had a fixed honesty.
- A private information upgrade that shows the kitty before bidding, beside The Informant and Peek.

Each touches rules settled elsewhere: every seat counts cards against the deck it was dealt ([ADR 0042](0042-deck-exchange.md)), a card out of the round is out of it for every seat that knows of it ([ADR 0038](0038-plot-swaps-last-one-round.md)), boss twists bind whoever they bind while what the player buys acts for the player's seat alone ([ADR 0039](0039-cadres-work-for-the-household.md)), and villager traits must stay open to mechanics an expansion adds. All numbers are starting values in data, tuned with the balance harness ([ADR 0027](0027-balance-harness.md)).

## Decision

### The Handicap

- A boss twist (`data/modifiers/bosses/the_handicap.tres`, `HandicapEffect`), one of the officials in `data/run/boss_pool.tres`. It binds the player's seat, which holds every boss twist. Rules text: before each bid, some cards are drawn at random from the player's hand and set aside face up, out of play until the round ends.
- The count is `cards + (Year - 1) / years_per_card` (parameters in the `.tres`): 1 in Years 1 to 3, 2 in Years 4 to 6, 3 in Year 7. Year 8's boss is always the New Landlord.
- The `on_deal` hook runs after the deal and after every other deal effect. It draws on the deal stream from the player's dealt hand, in card-ID order, so the draw never depends on how the hand is held. Any card may be drawn, a joker included. The player never chooses. A redeal draws again.
- The cards go out of the round as a plot swap's set-aside card does: `DealResult.set_aside` holds them and they return with the next round's fresh deck. The kitty stays three cards. Marks stay with the slot in `CardMarks`.
- Every seat sees the cards face up, so the hook takes them off `DealResult.deck_counts`. No bot counts a set-aside card as unseen. This is [ADR 0042](0042-deck-exchange.md)'s rule with every seat knowing.
- The run logs `CARDS_SET_ASIDE`. The table lifts the cards from the hand and lays them face up under a "Set aside" stamp and a note naming them (`DealMoments`). With reduced motion, a replay or a skip, there is no beat.
- Boss twists are listed on the rules slip and the Rules sheet under their own head after the round's debuffs, since a boss is a rule in force for the whole Set and Appeal does not lift it. While the round holds set-aside cards, the slip's line names them.

### Honesty that falls with Famine

- A family definition may carry trait shifts (`FamilyDef.shifts`, each a `TraitShift`). While a run meter stands in a band or above, one of the five personality traits takes a given level in place of the family's own. A shift names the meter, band, trait and level, and the dossier line that reports it (`seen_key`). Two shifts of one trait that both hold: the later one in the list wins. When the meter falls below the band, the drifted level returns. Because it is data, an expansion's family can shift any trait against either meter with no new code.
- Qin's shift (`data/villagers/families/qin.tres`): Famine at its high band or above sets honesty Low. Honesty values are in `data/bots/personality_table.tres`; the band is in `data/run/meters.tres`.
- `TraitShifts.apply` runs at each round's start and again just before the claims on the Commons, so a claim reads Famine as it stands when made. Only families with shifts are touched.
- The dossier shows the shift's line only after the player has seen it: the run counts claims above the fair half made while a shift holds (`Observations.Kind.SHIFTED_CLAIMS`) and the line appears once the count is above zero.
- The count is a new column of the saved observations. `RunRecordMigrations.migrate_from_19` pads every family's row with a zero.

### The Tally Clerk

- A private Cadre (`data/modifiers/the_tally_clerk.tres`) and an information upgrade like The Informant and Peek: `InfoMarkerEffect` with no hooks, whose `info` parameter turns on `InfoView.KITTY`. It changes nothing in play.
- Sold at the black market (`data/run/market_pool.tres`) at unlock tier 0. Buying it adds the Resentment every black-market purchase adds (`private_purchase`).
- `InfoReveal.bid_info` fills an `InfoView` with the kitty while the player holds the flag; `RunLoop.bid_info()` returns it while the seat is bid for. The run logs `KITTY_SEEN` after the deal and after a redeal. The table lays the three cards face up under a note that only the player sees them, until the seat is chosen.
- No bot's input changes: a bot's `SeatView` carries no `InfoView`. `tests/integration/test_tally_clerk.gd` plays seeded rounds with and without the Cadre and requires every villager's bid and play to match.
- Its art is registered like every other Cadre's (`data/ui/art.tres`, `horror_config.tres`, `art/sources/manifest.csv`), and `tests/integration/test_art_stages.gd` fails any Cadre in `data/modifiers` without both stages.

### The content stamp

The boss officials join `ContentStamp.drawn()`: a boss is drawn by its place in the pool and the Handicap changes every deal of its Set, so a save made under other bosses resumes at its Quota's start ([ADR 0033](0033-saves-across-content-changes.md)). The Tally Clerk is in the market pool, which the stamp already reads. Family definitions stay out of the stamp, since a different claim on replay changes no command.

## Consequences

- A fifth official makes each boss rarer.
- Bots count correctly under the Handicap with no change of their own.
- The black market pool grows, so shelves and balance numbers shift from the first visit.
- Qin above the Famine band claims more and is caught more often. A caught lie adds to Qin's own Denunciation, so a hungry village sends Qin to reeducation sooner.
- Tests: `tests/unit/test_handicap.gd`, `tests/integration/test_handicap_round.gd`, `tests/unit/test_trait_shifts.gd`, `tests/integration/test_hungry_claims.gd`, `tests/integration/test_tally_clerk.gd`.
