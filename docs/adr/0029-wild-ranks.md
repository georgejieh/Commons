# ADR 0029: Wild ranks

- Status: Accepted (2026-11-15). Revised 2026-11-24: wild ranks and bigger bombs belong to the player's seat alone ([ADR 0039](0039-cadres-work-for-the-household.md)).

## Context

[ADR 0007](0007-classifier-rules.md) left wild substitution to the items that add wild ranks. The rules engine held a list of wild ranks and one rule about them (a bomb of a wild rank is the pure-wild bomb, below the rocket), but nothing let a wild card stand in for another. Chinese card apps (the laizi tables) disagree on the details. A play read from cards alone is no longer unique once a card can be any rank, so the rules must say who decides the reading and how plays are compared.

## Decision

### Rules

1. **Wild cards.** At most two ranks are wild at once. Every item that makes a rank wild is the player's, so only the player's cards of that rank are wild. A villager's card of that rank is a plain card. Jokers are never wild.
2. **Standing in.** A wild card is played as its own rank or stands in for any rank from 3 to 2. It never stands in for a joker, so it never makes a rocket. A play made only of wild cards is read with at least one at its own rank: two wild 7s alone are a pair of 7s.
3. **A play is declared.** A play is a set of cards and one reading. When the cards have more than one legal reading, the player picks one, strongest first. With one reading the play goes straight down. A bot's move is always a reading.
4. **Comparing.** A play is compared by its reading, as if each card were the rank it stands for, for every rule about rank.
5. **Bomb tiers**, high to low: the rocket, the pure-wild bomb (exactly four cards of one wild rank), the natural bomb (no stand-ins), the soft bomb (at least one stand-in). Within a tier the higher rank wins. Two large operators publish this order; a third puts the pure-wild bomb above the rocket, and the rocket was chosen.
6. **Bigger bombs** (only under Industrialization). Five or more cards read as one rank are a bomb, and only the player may play one. More cards beat fewer, whatever the tier; at equal size the tiers of rule 5 decide, then rank. The rocket still beats every bomb, and a villager answers a bigger bomb with the rocket alone.
7. **Scoring.** Grain comes from the cards as printed (a wild 7 standing in for a queen scores as a 7). A card scores as a body card or a kicker by where the reading puts it. Rate comes from the reading's hand type. Marks stay with the card. Modifiers that look at a card (suit, printed rank, kickers' own cards) read the card; modifiers that look at the play (hand type, length, bombs) read the reading. A soft bomb is a bomb for every rule about bombs.
8. **Class Label** treats a wild card as the rank it stands for. Rules that take a highest or lowest card count a wild card at its own rank. Night Shift asks whether any legal reading beats the table.
9. **Everything else is unchanged.** Wild cards are ordinary cards for dealing, the kitty, the plot, Levy, Redistribution, Mutual Aid and the count of cards left.

Where a play's stand-ins could fill the body or a kicker, they fill the body first, lowest printed rank first, then lowest ID. Bots and rollouts never use a wild card as a kicker or to complete the four of a four-with-two; the round still accepts both from the player.

`Pattern` carries the reading and the cards really spent, and `Pattern.main_wild` records whether the main rank was wild under the rules of the seat that played it. `core/rules/play_comparator.gd` orders bombs. The rules are `wild_ranks` and `rocket_above_wild_bomb` in `data/rules/rule_params.gd`.

### The three items

They are unlock tier 4, open after four finished runs.

| Item | Kind | Rule |
| --- | --- | --- |
| Model Worker | Campaign | Before the first play, one rank drawn at random is wild this round. A rank already wild gains a second; with two wild it cannot be used. |
| Mass Line | Reform | Every round, one rank drawn with the deal is wild. It is drawn again on a redeal. |
| Industrialization | Reform | Bombs may hold five or more cards. Each card past the fourth adds Zeal. |

Costs and the Zeal step are in `data/modifiers/campaigns/model_worker.tres`, `data/modifiers/reforms/mass_line.tres` and `data/modifiers/reforms/industrialization.tres`. Industrialization also counts five or more cards of a rank reached through the private plot.

The wild rank is drawn on the deal stream after the deal, so the deal itself does not change. Model Worker is used at the opening (a peasant) or on the landlord's first turn, never during the bid.

### Screen and bots

- A call-out names the wild rank in words ("Sevens are wild") and the rules strip names it for the round. Every wild card carries a red ribbon. A played wild card that stands in for another rank shows that rank beside its own.
- The reading picker appears only when there is a choice, lists each reading in words, and works with keyboard and gamepad. The hint's reading plays without the picker while the selection is still the hint's cards. The Rules sheet has a section on wild ranks while one is in force.
- All four bot tiers choose from moves the generator produces, each with its reading, so none can play an illegal one. Medium, Hard and Expert count wild cards as cards that can complete a set. Hard and Expert count played cards by the cards really spent and treat a bomb of any rank as possible while a rank is wild. Bids count each wild card at `wild_card_points` (`data/bots/default_weights.tres`).

## Consequences

- Classifying a set of cards returns every legal reading, and move generation enumerates readings with their stand-ins.
- The rules property tests run with no wild rank, one and two, with and without bigger bombs: every generated move is legal, every legal reading of a random selection is generated, and comparison is a strict order.
- The run save records the wild ranks of the round, and a recorded play carries its reading, so a round replays.
- `tools/tournament.gd` takes `--wild N` and `--big-bombs`, which apply to every seat because they measure the bots.
- A run outside the profile (the demo, the tutorial) opens tiers 0 to 3 only. The balance harness opens every tier.
- Expert's search time rises with a wild rank. A 20-deal sample gave a p99 of 403 ms with one wild rank against 355 ms with none, over the 300 ms deadline; the sample is too small to settle it.
- Rejected: the pure-wild bomb above the rocket.
