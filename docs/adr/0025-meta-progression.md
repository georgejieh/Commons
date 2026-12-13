# ADR 0025: What carries between runs

- Status: Accepted (2026-11-15). Revised 2026-11-27: a failed profile write no longer loses a finished run.

## Context

Four things carry across runs: lineage, village history, unlocks and stakes. [ADR 0018](0018-escalating-corruption.md) adds corruption and [ADR 0021](0021-starter-content-set.md) gives content its unlock tiers. The saved shape, its numbers and the rules that join them needed deciding, along with three gaps: the app had to start a full run with the village roster, no rule killed or deposed a villager though the roster has both states, and a warm memory did nothing at the table.

The pillars: power grows a little between runs through unlocks; when the player gets stronger the game gets harder because of it; the look of the game changes across playthroughs.

## Decision

### The profile

One profile file, separate from the run save; losing the run save never touches it. `ProfileData` holds: `memory` (the village's memory of the player), `generation`, `finished_runs`, `wins`, `landlord_endings`, `history` (one entry per finished run, newest last, capped at `HISTORY_CAP`), `lineage`, `stake` (highest unlocked), `corruption` (0 to 100), `seen` (one-time tips), `surname`, and the markers described next.

- **Written once.** Two files cannot be one transaction, so the profile remembers what it took. Each run has an ID (the seed and start time, in `RunState`). A finished run is recorded only if `history` does not hold its ID. Memory and corruption are committed per Quota: the profile keeps the run ID and the last Quota taken (`committed_run`, `committed_quota`) and takes a Quota only if it is later. A crash between the two files repeats nothing and loses at most one Quota's corruption. `ProfileCommits` does this.
- **Only full runs count.** The demo, the tutorial and the balance harness never write `finished_runs`, `wins`, `history`, `lineage`, `stake` or `corruption`. An abandoned run adds no history entry and leaves no lineage; the memory and corruption of the Quotas it finished stay.
- **A failed write.** `ProfileCommits.commit` returns the write's `Error`. After a failure the controller owes the profile and tries again at the next Set's end, on resume, and when `RunController.is_profile_whole` is asked. Leaving a finished run asks first; while the profile cannot be written the run save is kept, so Continue opens the ending again. A Quota's memory is not lost while the run goes on, because `RunState.memory` holds the whole run's counts. That Quota's corruption events are dropped, since only the Quota being taken is applied.

### The full run

- New Run starts the eight-Year run (`data/run/default_sets.tres`) with the village roster. The run save records the kind of run, household, stake and the count of finished runs it started with, so Continue rebuilds the run saved.
- The demo is a second, shorter run for development and automated UI walk-throughs, started only by the `--demo` flag.
- When a run finishes, the ending page shows, the profile takes the record, and returning to the title clears the run save. The pause menu has Abandon run, with a confirmation.

### Villagers who die or are deposed

- **Starvation.** At a Quota's end, if Famine is in its high band and no family has starved yet this Year, one of the two families seated in that Quota dies: the one fed less at the Commons split (`fed` in the Quota's summary), the later seat on a tie. A sent-down youth fills the seat. A boss never dies this way. The limit per Year is data (`VillageFates.starve`, `starvations_per_year`).
- **Deposing.** A risen villager who returns as a boss and whose Quota the player meets is deposed: out of the boss pool for the run and out of the village until the next Year.
- **Denouncing.** Anonymous Letter is the denunciation: the family it forces to pass counts as denounced by the player. A wasted Letter denounces nobody.
- Death and deposing last one run; the next roster starts whole, and the dead family's heirs remember through the memory.

### Unlocks

- **Content.** Every Cadre, Campaign, Directive, Reform and envelope has an `unlock_tier`. A tier is open when the run's starting count of finished runs is at or above it. `RunUnlocks` filters every way an item is offered: shop stock, envelopes and their contents, and the Cadre reeducation gives. The filter reads the count saved with the run, so loading a save rebuilds the same pools. Runs outside the profile (the demo) open every tier below the wild-rank tier ([ADR 0029](0029-wild-ranks.md)); the balance harness opens all. Debuffs have no tier.
- **Villagers** join the roster by finished runs, and one after a landlord ending (`data/villagers/families/`).
- **The collection page** shows every kind. A locked item is a blank sheet with only its tier.

### Households, lineage and stakes

- **Households** are the starter decks, picked at run setup (`data/run/households/`, `HouseholdDef`). A household sets what the run begins with, and a stronger start is paid for in Resentment and sometimes Denunciation. That is the pillar: the player's advantage makes the game harder. The cost also bears on The Commons, whose limit on final Resentment is low ([ADR 0024](0024-endings.md)).
- **Lineage.** Each run is the next generation of the same family, and the last finished run leaves one thing to the next, by the class it ended in (`data/run/lineage.tres`, `LineageParams`). Class itself never carries.

| Last run ended | The next run starts with |
| --- | --- |
| Landlord, any ending | An heirloom: one Model plot card of a high rank |
| Peasant, any ending but Labeled | One loyal family |
| Labeled | Extra Denunciation, nothing else |
| The Commons | Two loyal families |
| A death | Nothing |

- **A loyal family** is chosen when the run ends: among families not dead, deposed or in reeducation, the one with the lowest weighted grudge, the earlier in roster order on a tie. If its grudge is not below zero, nobody is loyal. In the next run its memory is set to a fixed number of feedings. At the table a warm family's cooperation as a teammate rises by `warmth * loyal_cooperation` (`data/villagers/memory.tres`). It changes nothing as an opponent. This holds for every warm family, so feeding the village pays at the table.
- **Stakes** are a ladder of harder rule sets (`data/run/stakes/`, `StakeDef`). Winning a full run at the highest unlocked stake unlocks the next, and the player picks any unlocked stake at setup. Each keeps every rule below it. A stake changes only numbers the game already has (Quota targets, the store's slots, starting meters, audit faces, ladder budgets), handed to the run as its own copy of the data.
- Amounts of the same thing from household, lineage and stake are summed.

### Corruption

[ADR 0018](0018-escalating-corruption.md) stands. The events and weights are in `data/run/corruption.tres`; each is an attribution rule: the game counts the circumstance and does not claim to prove the cause. Free-riding and hiding grain are not events because the game has no clean record of either.

- The stage is `min(floor(corruption / 10), 9)`, read by `ArtStages.stage()`. The horror-intensity setting caps the stage shown: at intensity `i` from 0 to 1, no art above stage `round(9 * i)`. The stage in use is latched when a run starts and at each round's start, never inside a round.
- The Commons sets corruption to 0 after that run's last events are applied. The reset is instant and silent. Deleting the profile also resets it, and nothing else lowers it.
- It is hidden. A development build takes `--corruption N` and `--corruption-stage N` to set it for the session.

### History and card designs

- The history page lists the family's past generations from `history`, newest first: generation, ending, class, Year, and the families that died, kept as surname keys so a sent-down youth is still named after the run is gone.
- A card back is a cosmetic choice in Settings (`game/run/card_backs.gd`) and does not change play. Backs unlock by finished runs.

## Consequences

- The run save carries the run's ID and kind, household, stake and starting count of finished runs.
- All runs (app, demo, tutorial, balance harness) start through one place, which takes the set, household, stake, lineage and whether the profile is written.
- Starvation makes high Famine cost a neighbour as well as a meter, so balance must check it does not turn a hard run into a lost one by emptying the table.
- Rejected: one file for run and profile (a lost run save would lose the profile); counting the demo or tutorial as runs.
