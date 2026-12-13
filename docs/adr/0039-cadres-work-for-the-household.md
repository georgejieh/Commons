# ADR 0039: Cadres work for the household

- Status: Accepted (2026-11-24)
- Supersedes: the earlier rule that an unlocked variant applies to every seat including the bots unless the Cadre says otherwise, and the sentence of [ADR 0032](0032-second-content-wave.md) that a collective Cadre applies to every seat where its text is about plays.

## Context

The communal deck lets a villager hold the cards of the player's combo. When Cadres also changed the villagers' rules, the villager used the player's Cadre with those cards, and Cadres that change play (for example making 3s outrank 2s) won tricks for the other side. The communal deck stays, because sharing it is the game's commentary. The items the player buys must stop working for the other side.

## Decision

1. **Anything the player buys that changes how the game is played acts for the player's seat alone.** This covers what is legal, what beats what and what a card may stand in for, and applies to every kind of item (Cadre, Reform, Campaign, Directive, plot upgrade). `SeatScope.rules_reach` returns the holder's seat for all of them; only debuffs and boss twists reach every seat.
2. **Scoring keeps its own reach.** `SeatScope.score_reach` gives a Cadre's scoring hooks to the holder's plays. A collective Cadre with `counts_for_teammate` set also scores the teammate's plays while the holder is a peasant. It never scores the holder's opponents. Only a collective Cadre with a scoring hook may set the flag (`ModifierValidator`). Directive hand levels and Model cards score as before.
3. **Round and economy effects of a collective Cadre that speak of the peasants act only while the holder is a peasant.**
4. **Wild ranks belong to one seat.** `SeatRules.set_wild_ranks(ranks, seat)` takes the seat they are wild for. A villager's card of that rank is a plain card in hand, in play, in the bots' plans and in scoring. Whether four of a rank are the pure-wild bomb is decided by the playing seat's rules and marked on the play (`Pattern.main_wild`); `PlayComparator` reads the mark, not the rules of the seat comparing. The tournament's `--wild` and `--big-bombs` keep wild ranks for every seat by calling `set_wild_ranks(ranks)` without a seat.
5. **Only the player may play a bomb of five or more cards.** A bomb's comparison key holds its card count and the comparator puts size before kind and rank, so against a bigger bomb a villager has only the Rocket. This needed no new check.
6. **Rule-changing hands are the holder's.** Shock Brigade and Double-Share Plough allow chains of a length a villager's rules do not. A villager cannot lead or answer one in kind; it passes, or plays a Bomb or the Rocket. Chains of the usual length are answered as always.

### Mixed rank orders in one trick

A rank map orders ranks 0 to 14 per seat, and moving a rank shifts the ranks between it and its target. Reading one seat's map against another's gave wrong results (a promoted 3 level with a villager's 2, ranks it passed one step weaker than a villager's). Alternatives:

- Compare both plays in one seat's map: the Cadre would then work for the villager.
- Put every rank map on a finer scale: the bots' weights are tuned on the 0 to 14 values and many readers use them.
- **Keep the order and add standings (chosen).** Each seat's `SeatRules` also builds standings: the same order on a scale where printed ranks are `Standing.STEP` apart, built by running the same rank hooks again. `RankShift` drops a moved rank just above its target and moves nothing else; `ReversedRanks` turns standings over about the middle. Ranks no effect moved stand level across seats. Only a play's comparison key reads standings. Bots' plans, hand sorting and card notes use the order. `Pattern.same_reading` compares shape and main rank, not the key.

### Bots

The round decides what is legal from each seat's own rules and standings, so bots choose among legal moves only. Forecasts about other seats read those seats' rules too:

- `BotTable.of_seat` carries every seat's rules, order and standings, before and after a bomb in the trick. A table made from one seat's rules, as the tournament makes, plays every seat the same way.
- Expert's rollouts decide each seat under its own table and turn orders over when a bomb lands.
- Whether a group is a control asks each opponent's rules and standings. `Controls.threat_rules` counts unseen wild cards only under opponents whose rules hold them.
- Whether a teammate's card is weak reads the teammate's order.

### Text

Each Cadre's rules text says whose plays it acts on ("your" for the holder). A collective scoring Cadre ends with the line from the string key `modifier.counts_for_teammate`, added by `item_text.gd` when the flag is set. Iron Rice Bowl is collective but speaks of "your plays" and caps "your Rate", so it stays the holder's alone.

## Consequences

- The player's combo stays the player's: a villager holding its cards plays and scores them as plain cards.
- Collective Cadres are weaker when the player is landlord, and the landlord route gains a little, since the player's scoring Cadres no longer pay the two peasants. The balance harness ([ADR 0027](0027-balance-harness.md)) measures it.
- Nothing saved changes. `RunState.wild_ranks` and the per-round draw replay to the same state and are read as the player's ranks. A command in an older save that no longer applies falls back to the Quota's checkpoint ([ADR 0033](0033-saves-across-content-changes.md)).
- Anonymous Letter is unchanged: it takes a choice from a villager and gives them nothing.
