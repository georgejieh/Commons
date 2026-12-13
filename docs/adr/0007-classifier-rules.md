# ADR 0007: Reading a play and the kicker rules

- Status: Accepted (2026-10-31)

## Context

The game needs one reading for any set of cards, and a rule for ambiguous ones. The rules table leaves three kicker questions open: whether a chain rank's spare card can be a kicker, whether single wings may form a pair, and whether a quad may carry both jokers. The cross-check source for the rules is [Pagat](https://www.pagat.com/climbing/doudizhu.html).

## Decision

`Classifier` reads the histogram of ranks holding 1, 2, 3 and 4 cards, a fixed 15-rank scan with no subset search. The order is rocket, then bomb, then the body shape the histogram fixes: a quad means four-with-two, trios form the whole chain, and otherwise the cards are a chain of pairs or singles. Under the default rules a count vector has at most one reading after the rocket and bomb.

Kicker rules follow Pagat:

- Kickers differ in rank from the body. A rank with four cards is never split between an airplane's body and its wings.
- Every trio in the play must be in the chain. A trio cannot be a wing, and a separate trio makes the play invalid.
- Single wings are either all different ranks, or pairs that fill two single-wing slots each (`single_wings_may_pair`). 4-4-4-5-5-5-9-9 is legal. 3-3-3-4-4-4-5-5-5-6-7-7 mixes a single with a pair and is not.
- Pair wings are different ranks from each other, so a bomb cannot be two pair wings.
- Both jokers can never be kickers (`rocket_may_be_kicker` is false), on wings or on a quad.

These flags are parameters of `RuleSet`, set in `data/rules/default_rules.tres`. How a wild card is read as another rank is decided in [ADR 0029](0029-wild-ranks.md).

## Consequences

- Classification stays a fixed-cost scan, and `MoveGenerator` can match it exactly.
- A rule that makes two readings legal, such as trios carrying trios, must add a tiebreak (the reading with the highest main rank) in the same change.
- Rejected: searching subsets of the cards for a reading, which is too slow for bots.
