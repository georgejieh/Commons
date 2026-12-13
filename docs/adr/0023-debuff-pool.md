# ADR 0023: The debuff pool

- Status: Accepted (2026-11-15). Tier budgets and numbers are in data and tuned there.

## Context

Debuffs are the game's roadblocks. They never build toward anything, and the player sees the whole ladder before the Quota starts. A debuff that takes more from a stronger build is working as intended.

The design's debuff table used terms the game does not have: Zeal has no base per hand type ([ADR 0020](0020-grain-rate-zeal.md)), an audit is a die ([ADR 0021](0021-starter-content-set.md)), and one debuff shared its name with a Cadre. Some rows also needed rules for cards that leave a hand and for what repeats while a debuff stays in force.

## Decision

The pool is `data/run/debuff_pool.tres`; each debuff is a `.tres` in `data/modifiers/` with a tier (1 to 4) and a lever. `DebuffLadder` draws one debuff per round of a Quota, never repeats one, never lets a tier exceed the round number, and never gives two debuffs the same lever.

General rules:

- **No card leaves the table.** The dealer and the no-shuffle deal need all 54 deck cards, and the bots count unseen cards from a full deck. A debuff that takes a card moves it to another hand through `RoundState.trade()`, which keeps the public kitty honest.
- **Debuffs apply to the player only**, unless the row says otherwise.
- **A debuff stays in force for the rest of its Quota.** One drawn for round 2 also applies in rounds 3 and 4. "Each round" means each round it is in force.
- **Random choices** (the Slogan's hand type, the confiscated Cadre, Redistribution's cards, the seized plot card) are drawn on existing seeded streams at fixed points, so a save replays them. The Slogan's hand type is drawn with the ladder, shown with it and saved with it.
- **Marks travel with cards.** A stamped or Model card moved by Levy or Redistribution keeps its mark for the round, and a deck card's saved mark stays with its deck ID. A stamp scores only for its owner.

| Tier | Debuff | Rule |
| --- | --- | --- |
| 1 | Short Supply | The next state store shows one fewer Cadre. |
| 1 | Slogan of the Week | One hand type, named with the ladder, scores at half its Rate, rounded up, before any Rate cap. Rocket is never named. |
| 2 | Levy | Each round, after the kitty and before the plot swap, your highest card goes to the player on your left and you get their lowest. |
| 2 | Work-Point Audit | Two more die faces mean an audit, for every claim (`faces` in its data). The cap of [ADR 0021](0021-starter-content-set.md) still applies. |
| 2 | Night Shift | The first time each round you could pass, you must play if you hold anything that beats the table. With nothing that does, you pass as usual. |
| 2 | Grain Tax | 20% of what you bank each round is taken before it counts toward the Quota, rounded against you. |
| 2 | Shared Kitchen | One private-plot swap a round. |
| 3 | Confiscation | Each round, one of your Cadres, drawn at the round's start, does nothing for that round. |
| 3 | Glass Walls | Both opponents see your hand. Bots that reason about hidden hands are given the player's cards, a path that otherwise does not exist. |
| 3 | Redistribution | Each round, after the kitty and before the plot swap, every player passes 2 random cards to the player on their left. |
| 3 | Overtime | You bank a round's score only if your side goes out first. |
| 4 | Big-Character Poster | Each round your side loses, Denunciation rises by a full band. |
| 4 | Hungry Winter | Each round your side loses, Famine rises by a full band. |
| 4 | Plot Seized | No plot swap. One random plot card is destroyed for the run, with its marks, when this first comes into force. |

The tier 1 to 4 debuffs of the original set are Ration Cut, Paperwork, Morning Meeting, Straightened Lines, Criticism Meeting and Inverted Order, in the same pool.

## Consequences

- "Show Trial" the debuff is named **Big-Character Poster** (`big_character_poster`), because Show Trial is a Cadre.
- A full band is the width of a band in `data/run/meters.tres`.
- Appeal lifts what the newest debuff still does this round. Cards already moved stay moved and a destroyed plot card stays destroyed.
- If Overtime and Overfulfillment are both in force, losing banks nothing and winning banks the Campaign's multiple.
- Confiscation lasts the round and no more. A Cadre left out of a Quota's last round would otherwise also miss the Quota's end, when counters such as Ration Coupon's and payments such as Seed Grain's are settled.
- Each debuff has a scenario test and string keys, and the table shows when a card or Cadre visibly changes hands.
- Rejected: a debuff that removes a card from the game.
