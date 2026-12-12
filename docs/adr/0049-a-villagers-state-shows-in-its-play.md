# ADR 0049: A villager's state shows in its play

- Status: Accepted, 2026-12-11. The design lead's first version for P5.2g, standing in for the owner, who judges by playing the next build; the arithmetic at the scale's ends, where the levels are set, the boss's and the mirror's cases and the words are the agent's. Every number here is a first value in data, to be judged by play and tuned with the balance harness ([ADR 0027](0027-balance-harness.md)).
- Scope: what a villager family's own hunger and watch ([ADR 0048](0048-villagers-go-hungry-and-are-watched.md)) change in how it bids, bombs and backs its teammate, and what its marks' hover slips say about it. Builds on the trait shifts of [ADR 0043](0043-handicap-hungry-honesty-and-kitty-sight.md).

## Why this needs a decision

The owner, after playing the build with the marks on the seat cards: "I think it would be nice if the NPCs play differently when they are under different status effect, such as denounced/hungry ... without changing the way they play much, we can nudge a NPC to try to play hands with higher points value when they are hungry or play more conservatively when they are denunced ... it would be interesting to see play style changing slightly because of the status the NPCs are under."

Until now a family's hunger and its own Denunciation changed one thing: the honesty it claims at. Its HUNGRY, STARVING, "Under review" and Reeducation marks said the state; nothing at the table showed it.

## Decision

**The rule.** A state moves a family's own trait levels, as drift left them, by whole levels, for as long as the state holds. Nothing else about the bot changes: its tier, its weights and its search are its own.

| State | Ambition (bids for the seat) | Bomb aggression | Cooperation (passes on its teammate's play) | Honesty (ADR 0048) |
| --- | --- | --- | --- | --- |
| Hungry | +1 level | +1 level | own | -1 level |
| Starving | highest | highest | -1 level | lowest |
| Watched ("Under review") | -1 level | -1 level | +1 level | +1 level |
| Marked (Reeducation due) | lowest | lowest | highest | +1 level |

A hungry family wants the landlord's bank: it bids for the seat on weaker hands and plays its Bombs sooner. A watched one keeps its head down: it bids only on stronger hands, holds its Bombs and lets its teammate's play stand. Grudge is not moved. The levels are Low, Mid and High, so with the personality table's numbers (`data/bots/personality_table.tres`) a step of ambition is 2 or 3 bid points off the bar, and a step of bomb aggression moves the cards at which a landlord counts as running away by 3 or 12.

**The moves are data.** `data/villagers/state_moves.tres` (`StateMoves`) holds, for each band, the levels each trait moves by, keyed by the trait's name; a trait a band does not name stays where it is, so an expansion can move grudge, or a new trait, with no code. A move as long as the level scale (two levels) or longer sets the trait at that end: "highest" is +2 and "lowest" -2. Honesty's moves, which ADR 0048 wrote in code, are in the same table.

**The order, once.** `VillagerStates.level` works out every trait, honesty included: the hunger's band moves the family's own level first, then the watch's band moves it from there, and the result is clamped to Low and High only once both have moved it. A move to an end sets the level there before the watch moves it. So:

- A hungry, watched family is back at its own levels.
- A starving, watched one is one level under the highest for ambition and Bombs, and at its own cooperation.
- Marked after hunger is the lowest ambition and Bombs and the highest cooperation, whatever the hunger.
- At the ends, clamping once is the order honesty was built with: a family of Low honesty that is hungry and watched claims at Low, not Mid. The brief's shorthand, "a hungry, watched family is back at its own levels", holds for every own level because of it; clamping after each move would leave a High family hungry and watched at Mid ambition.

**A family's own shifts.** Where a shift (ADR 0043, `FamilyDef.shifts`) sets a trait the state also moves, the shift sets the base and the state moves it: a shift is what the family is under a run meter, the state is what this household's own Quota and record did to it, and both show. Honesty keeps ADR 0048's rule, the lower of the state's level from the family's own and the shift's, unchanged: no family's shift touches the three traits today, so the difference is only in data an expansion might write.

**Where and when.** `TraitShifts.apply` sets every seated family's traits through `BotConfig.take_traits`, a family without shifts included, at the moments it already ran (each round's start and just before the claims) and, new, just before a round's bidding (`RunLoop._start_round`): the bid is decided before the round starts, so without it the first round of every Set would bid by the family's unmoved ambition and a watch would reach the bid a round late. It draws no random number, and a level is never saved: the state is, and the level is worked out from it.

**What is left as it was.** Before this change a family without shifts had only its honesty set (`take_honesty`, now gone), so the rest of its config was never touched. That kept three things, which stay as they were:

- **A mirrored config.** `PlayerStyle.mirror` sets a config's ambition from the player's bid rate, its type bias from the player's hand types, and its tier to Medium or above, for Deng (`mirrors_player`) and the New Landlord's seat 1. `take_traits` never touches the tier or the type bias, and now leaves a mirrored config's ambition alone (`BotConfig.mirrored`, set by the mirror), so a mirror's ambition is the player's whatever its state; its Bombs and cooperation are its own family's and move. This also fixes a case that could happen before: Qin, the one family with a shift, took its traits through `take_traits` every round, so Qin seated as the New Landlord lost the mirror's ambition to its own.
- **A boss's seat.** The risen family that holds seat 1 as a boss (`RunState.boss_family`) plays as itself: its three traits are not moved. Its honesty moves as ADR 0048 built it. The New Landlord's seat 1 is a roster family with a mirrored config, not `boss_family`, as everywhere else in the rules (its hunger moves at a Quota's close, and it can starve); it is treated as one.
- **A run with no roster.** The arrival, whose scripted villagers answer every decision from their script, and the demo seat no roster, so `TraitShifts.apply` returns before it touches a config, as before.

**Higher-value hands: not taken.** The brief allowed a small bias toward the pattern types that score most for a hungry family if it was a few lines. `BotConfig.type_bias` is the mirror's: it holds the player's hand-type shares for Deng and the New Landlord. A state that set it would clobber the mirror's, and one that added to it would need the mirror's bias kept apart to take its own back off when the state ends. That is more than a few lines, so a hungry family plays its higher hands sooner only through its bomb aggression.

**The player is told.** Each mark's hover slip gains one sentence in the slips' voice:

- Hungry: "Bids for the seat on weaker hands and plays its Bombs sooner."
- Starving: "Bids for the seat on weak hands and plays its Bombs early."
- Under review: "Bids for the seat only on stronger hands and holds its Bombs longer."
- Reeducation: "Bids for the seat only on strong hands and holds its Bombs back."

They say "the seat", as the bid's own lines do ("Called the seat"): written "the landlord seat", the word Landlord brought its keyword's meaning under the slip, and the Starving slip, with Quota, Famine and Bomb already there, stood 714 px tall at the Largest text and ran onto its card and the board's bottom bracket (`test_seat_mark_tips.gd`). Each slip says what its mark does alone; a card carrying a hunger and a watch mark has both slips, and the order above decides. The Rules booklet has no page on villagers' marks, so nothing there changes.

## Considered and not taken

- **New bot logic per state**, such as a hungry bot that searches for the highest-scoring play. It would be a second policy to keep right beside the tiers, and the owner asked for a nudge, not another player.
- **Changing tiers**, a hungry family playing a tier higher or a watched one a tier lower. Strength is the family's character and its rise ([ADR 0028](0028-names-and-generations.md)); a tier step is far larger than a nudge and would read as the bot getting better or worse at cards.
- **A hidden effect with no words.** A change of play the player cannot read on the card is the hidden state ADR 0048 turned down; the slips say it.

## Consequences

- A hungry family takes the seat more often and spends its Bombs sooner, so it banks more as landlord when it wins and loses more of the round's stakes when it does not ([ADR 0047](0047-a-round-has-stakes.md)); a starving one also backs its teammate a little less, and as the player's teammate its effort falls further when the player takes more than a fair share (`FreeRiding.effort` reads cooperation). A watched family leaves the seat to others, holds its Bombs, and as the player's teammate backs the player's plays more.
- Old saves: no schema change. A save resumed mid-Set replays its Set's commands with villagers now bidding and playing by their state; where that changes a bot's bid or play so a saved command no longer fits, the save resumes from its checkpoint, as ADR 0033 and ADR 0047 describe.
- The tournament and Expert tools play rounds with no run or roster, so nothing in them changes. The soak's and the balance harness's runs seat a roster, so villagers there now play by their state. What the cloud's runs must answer: that mixed is still above private above collective above zero; whether households that go hungry now win back their own Quota sooner as landlords (the `households_met` and `households_missed` columns, and `hungry_quotas` and `starving_quotas`, against the last nightly); whether private, which pushes its neighbours hungry, now faces bolder landlords and earlier Bombs and falls further; and that the soak has no refused command, refused bot action or resume that is not the run saved.
- `tests/unit/test_state_play.gd` holds the moves as data, every state alone and together from every own level with clamping at both ends, honesty by the same order, `TraitShifts.apply` for a family with and without a shift, a shift setting the base the state moves, a boss's seat, a mirror and a run with no roster. `tests/integration/test_state_play_run.gd` plays the first round of 24 seeded Sets with Li at its own counts, hungry and watched: Li hungry never passes a bid its own self called and calls on some its own self passed, Li watched the reverse, with no refused bot action; and a save made a round into a Set with Li hungry and Wang watched resumes to the same configs and the same Set's end.
