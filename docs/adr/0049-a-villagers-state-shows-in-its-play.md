# ADR 0049: A villager's state shows in its play

- Status: Accepted (2026-12-11)

## Context

A family's hunger and its own Denunciation ([ADR 0048](0048-villagers-go-hungry-and-are-watched.md)) changed one thing: the honesty it claims at. The marks on the seat cards said the state, but nothing at the table showed it. Villagers should play a little differently under a status, bidding and bombing in a way that fits it, without becoming a different bot. Numbers are first values in data, tuned with the balance harness ([ADR 0027](0027-balance-harness.md)). This builds on the trait shifts of [ADR 0043](0043-handicap-hungry-honesty-and-kitty-sight.md).

## Decision

**The rule.** A state moves a family's own trait levels, as drift left them, by whole levels, for as long as the state holds. Nothing else about the bot changes: its tier, weights and search are its own.

| State | Ambition (bids for the seat) | Bomb aggression | Cooperation (passes on its teammate's play) | Honesty |
| --- | --- | --- | --- | --- |
| Hungry | +1 level | +1 level | own | -1 level |
| Starving | highest | highest | -1 level | lowest |
| Watched ("Under review") | -1 level | -1 level | +1 level | +1 level |
| Marked (Reeducation due) | lowest | lowest | highest | +1 level |

A hungry family wants the landlord's bank: it bids on weaker hands and plays its Bombs sooner. A watched one keeps its head down: it bids only on stronger hands, holds its Bombs and lets its teammate's play stand. Grudge is not moved. The levels are Low, Mid and High; their numbers are in `data/bots/personality_table.tres`.

**The moves are data.** `data/villagers/state_moves.tres` (`StateMoves`) holds, per band, the levels each trait moves by, keyed by trait name. A trait a band does not name stays where it is, so an expansion can move grudge or a new trait with no code. A move as long as the level scale (two levels) sets the trait at that end: "highest" is +2 and "lowest" is -2.

**The order.** `VillagerStates.level` works out every trait, honesty included. The hunger band moves the family's own level first, then the watch band moves it from there, and the result is clamped to Low and High once both have moved it. So a hungry, watched family is back at its own levels, a starving, watched one is one level under the highest for ambition and Bombs, and a marked family has the lowest ambition and Bombs and the highest cooperation whatever its hunger. Clamping after each move would leave a High family that is hungry and watched at Mid ambition.

**A family's own shifts.** Where a trait shift (ADR 0043, `FamilyDef.shifts`) sets a trait that the state also moves, the shift sets the base and the state moves it. Honesty keeps the rule of ADR 0048: the lower of the state's level and the shift's. No family's shift touches the three other traits today.

**Where and when.** `TraitShifts.apply` sets every seated family's traits through `BotConfig.take_traits`, whether or not the family has shifts, at the moments it already ran (each round's start and just before the claims) and also just before a round's bidding (`RunLoop._start_round`), so the first round of a Set bids by the current state. It draws no random number. A level is never saved: the state is, and the level is derived from it.

**What stays as it was.**
- **A mirrored config.** `PlayerStyle.mirror` sets a config's ambition from the player's bid rate, its type bias from the player's hand types and its tier, for Deng (`mirrors_player`) and the New Landlord's seat. `take_traits` never touches tier or type bias, and leaves a mirrored config's ambition alone (`BotConfig.mirrored`), so a mirror's ambition is the player's whatever its state. Its Bombs and cooperation move.
- **A boss's seat.** The risen family that holds seat 1 as a boss (`RunState.boss_family`) plays as itself: its three traits are not moved. Its honesty moves as in ADR 0048. The New Landlord's seat is a roster family with a mirrored config, not `boss_family`, and is treated as a roster family.
- **A run with no roster.** The arrival and the demo seat no roster, so `TraitShifts.apply` returns before it touches a config.

**The player is told.** Each mark's hover slip (strings `seat.mark.*` in `data/strings/strings.csv`) ends with one sentence on how the family plays: hungry bids for the seat on weaker hands and plays its Bombs sooner, starving does so more strongly, under review bids only on stronger hands and holds its Bombs longer, and reeducation does so more strongly. The slips say "the seat", not "the landlord seat", because the keyword Landlord would add its definition and make the slip too tall at the largest text (`tests/integration/test_seat_mark_tips.gd`). A card with a hunger mark and a watch mark has both slips.

## Consequences

- A hungry family takes the seat more often and spends its Bombs sooner, so it banks more as landlord when it wins and loses more of the stakes when it does not ([ADR 0047](0047-a-round-has-stakes.md)). A starving one backs its teammate a little less; as the player's teammate its effort also falls when the player takes more than a fair share (`FreeRiding.effort` reads cooperation). A watched family leaves the seat to others and backs the player's plays more.
- A save resumed mid-Set replays commands with villagers bidding and playing by their state. If a bot's bid or play changes so that a saved command no longer fits, the save resumes from its checkpoint ([ADR 0033](0033-saves-across-content-changes.md)).
- The tournament and Expert tools play with no run or roster, so they are unchanged. The soak and the balance harness seat a roster, so villagers there play by their state. What those runs must answer: mixed stays above private above collective above zero; hungry households win back their own Quota sooner as landlords; private, which pushes its neighbours hungry, does not fall further than intended; and the soak has no refused command or action and no resume that differs from the run saved.
- Rejected: new bot logic per state, such as searching for the highest-scoring play (a second policy to keep right beside the tiers); changing tiers (strength is the family's character, [ADR 0028](0028-names-and-generations.md), and a tier step is far larger than a nudge); a bias toward higher-scoring hand types for a hungry family (`BotConfig.type_bias` is the mirror's, so a state would clobber it or need it kept apart); a hidden effect with no words (the slips say it).
- Tests: `tests/unit/test_state_play.gd` covers the moves as data, every state alone and together from every own level with clamping at both ends, honesty by the same order, `TraitShifts.apply` with and without a shift, a boss's seat, a mirror and a run with no roster. `tests/integration/test_state_play_run.gd` plays seeded Sets with a hungry and a watched family and checks bids, no refused bot action, and a resumed save reaching the same configs and Set's end.
