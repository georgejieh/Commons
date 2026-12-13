# ADR 0020: Scoring as Grain x Rate x Zeal

- Status: Accepted (2026-11-12). Replaces the earlier Grain x Zeal model.

## Context

A play scored `(hand-type base Grain + card Grain) x hand-type Zeal`, and each bomb or rocket doubled Zeal. J, Q and K were all worth 10 Grain. The result was hard to read:

- Grain looked random: a Single 9 showed 14 Grain because the hand type's base was hidden inside it, and a K counted the same as a 10.
- Zeal looked tied to the hand type, so modifiers that changed Zeal could not be told apart from the hand type.
- The hand type counted twice, once in Grain and once in Zeal, with a third hidden doubling for bombs.

## Decision

A play scores **Grain x Rate x Zeal**, and each part has one source.

- **Grain** is the sum of the scored cards' rank values plus additive Grain from modifiers. Rank values are in `ScoreParams.card_grain`: 3 to 10 at face value, J 11, Q 12, K 13, A 14, 2 15, Small Joker 16, Big Joker 17. Kickers score no Grain unless a modifier scores them. There is no hand-type base Grain.
- **Rate** comes only from the hand type and its level, from `ScoreParams.hand_rate`. Hand levels raise Rate and nothing else. The bomb and rocket doubling is folded into their Rates. A modifier may cap Rate (`PlayContext.rate_cap`).
- **Zeal** starts at 1 (`Scorer.STARTING_ZEAL`) and changes only through modifiers: `max(min_zeal, (1 + add_zeal) * mul_zeal)`. `min_zeal` is 0.5. Zeal can be fractional and is shown to the hundredth when it is not whole, so 0.75 never reads as 0.8.
- **Rate table.** Level 1 Rates are set by hand. For levels 2 to 10, each Rate keeps a reference play (the hand type's scored cards all valued 8, at the shortest legal length) close to its total under the old model. Where rounding would tie a level with the one below, the Rate goes up by one, so every row strictly increases. The numbers are written in `data/scoring/default_scoring.tres`, not computed at run time.
- The score breakdown's steps are card Grain, added Grain, Rate, Rate cap, added Zeal and multiplied Zeal (`ScoreTrail`).
- Modifier parameters stay integers, with Zeal in hundredths under names that start with `zeal_percent`, which `ModifierDef.text_values()` writes as decimals in rules text.

## Consequences

- Totals depend on rank: at level 1, plays of low cards score less than under the old model and plays of high cards more, because the base Grain no longer lifts every play by the same amount.
- Quota targets were not retuned, since the Rates were chosen to keep totals close.
- Bots rank moves with their own `CandidateScorer`, which does not read the scoring tables, so their play is independent of this change.
- `PLAY_SCORED` events and `PlayPreview` carry `rate` beside `grain` and `zeal`, and the ledger and action bar write "Grain x Rate x Zeal".
- Run saves hold no scoring tables or play scores. A save is the state at its Set's start plus the player's commands, so a run saved mid-Set under other scoring data replays that Set under the current data and may reach the target at a different point.
- Rejected: keeping hand-type base Grain and Zeal.
