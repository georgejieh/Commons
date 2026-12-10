# ADR 0048: Villagers go hungry, are watched, and show it

- Status: Accepted, 2026-12-09. The design lead's decisions for P5.2g, standing in for the owner, who judges by playing the next build; where each mark stands on the card, the events and the words are the agent's. Every number here is a starting value in data, to be tuned with the balance harness ([ADR 0027](0027-balance-harness.md)).
- Scope: a villager family's own hunger and its own Denunciation, what moves them, what they change in its claims and its fate, and how its seat card shows them. Builds on [ADR 0047](0047-a-round-has-stakes.md), where a caught liar is paid nothing from that split.

## Why this needs a decision

The owner played the build and asked two things: "there should be some type of punishment for NPCs that are caught asking for more than they deserve", and "there probably should have some visible indication on the NPCs whenever an NPC hits certain level of Famine or Denunciation or a combination of both (this way it will make the score actually matter for NPCs)."

Both were true of the code. A villager had one hidden number of its own, `RunState.villager_denunciation`, raised by the player's `caught_lie` row (3) for each caught lie; at a Quota's close a family at or over the Denunciation meter's mid (50) was sent to reeducation for a Set. Seventeen caught lies reach it, so it did not happen, and `ROSTER_CHANGED` had no reader but the audio, so the player would not have been told. A villager had no hunger at all: the Commons paid it a share, and the starvation rule ([ADR 0025](0025-meta-progression.md)) took the seated family fed least that Quota. Nothing on a seat card said anything about the villager itself.

## Decision 1: a villager's Denunciation is on its own scale

- **Its own row.** A caught lie adds `villager_caught_lie` to the villager's own count: 25, in the meter table (`data/run/meters.tres`) beside the player's rows. The player's `caught_lie` row (3) is the player's alone. The count runs from 0 to the meters' most (`meter_max`, 100). Logged as `VILLAGER_DENOUNCED`, as before, with the count reached now in `amount`.
- **Two bands, in data** (`MeterTable.villager_watched`, `villager_marked`): watched at 25, one caught lie; marked at 50, the meter's mid as before, two caught lies.
- **Marked.** A marked family that is active at the Quota's close is sent to reeducation for a Set and its count reset to 0 (`QuotaClose`), as before; only the threshold's source changed. Reeducation changes nothing else about the family: its hunger is kept.
- **The player is told.** The Set summary lists a family sent to reeducation the way it lists the starved and the deposed: "The {name} household was sent for reeducation." A family back from reeducation is named on the Set's sheet as the Set begins: "The {name} household is back from reeducation." For that, `Roster.prepare_set` returns the families it brings back, and `RunLoop.start_set` logs `ROSTER_CHANGED` with the status active for each, once the Set's log has started.
- **Frightened.** While watched or marked, a villager claims at one honesty level higher (Decision 2 gives the order).

## Decision 2: a villager has hunger, and the split moves it

- **State.** `RunState.villager_hunger[family_id]`, 0 to the meters' most, 0 for a family never seen. It is saved in the checkpoint, so run saves are schema 21: `RunRecordMigrations.migrate_from_20` gives a save from before it an empty dictionary. Run events are never saved (a save is a checkpoint and the player's commands, replayed), so the new event needs no migration.
- **What moves it.** At each Commons split, for each seated villager that claimed: its fair share is what the split would pay it if every claimant claimed the true need (`Banking.split` of the same pool over equal needs). Three rows in the meter table:

| Row | Amount | When |
| --- | --- | --- |
| `villager_fed` | -10 | Paid its fair share or more |
| `villager_short` | +15 | Paid less than its fair share, more than nothing |
| `villager_unpaid` | +25 | Paid nothing: caught, the pool forfeited (every claim caught) or the pool empty |

  A villager that holds the landlord seat and won the round is fed (`villager_fed`); one that lost is not moved. A family not seated, and the player's seat, are not moved. A run with no roster (the demo, the arrival) moves nobody. Each move is logged as `VILLAGER_HUNGER`: seat, the change, the hunger reached in `amount`, the family. `VillagerStates.after_split`, called by `RoundSettlement.split` after the audit has been answered.
- **Two bands, in data** (`MeterTable.villager_hungry`, `villager_starving`): hungry at 40, starving at 70.
- **Honesty.** A hungry villager claims at one honesty level lower than its own (as drift left it); a starving one at the lowest level. Watched or marked then raises it one level, after hunger has lowered it. Where the family's own honesty shift ([ADR 0043](0043-handicap-hungry-honesty-and-kitty-sight.md), Qin's) also holds, the lower of the two stands. `VillagerStates.honesty` works the level out; `TraitShifts.apply` sets it, the same mechanism as Qin's shift, at a round's start and again just before the claims, so a claim reads both counts as they stand when it is made. A family without shifts has only its honesty and its lie's share set (`BotConfig.take_honesty`), so a mirrored config keeps the rest.
  - As written in the brief, "a starving, watched villager lies like a hungry one": true for a family whose own honesty is High (Low raised to Mid, as High lowered once). For a family of Mid honesty, hungry is already Low, and starving and watched is Mid. The rule built is the brief's order of operations, not the shorthand.
- **Starvation.** At a Quota's close, when the player's Famine is in its high band and no family has starved yet this Year (unchanged), the hungriest seated family that is not a boss starves; on a tie the one fed least that Quota (the summary's `FED` count), then the later seat, as before (`VillageFates.starve`).
- **What it is for.** The player's own uncaught lie pays the neighbours short, and they go hungry where the player can see it; a hungry neighbour lies more; a caught one is paid nothing and goes hungrier, and is watched.

## Decision 3: the seat card shows it, as the office's marks on a household's record

The seat card is the brigade office's record card for a household, with its photograph under a clip ([ADR 0046](0046-the-table-is-a-desk-under-glass.md)). A household's state is shown as what an office does to such a card: it stamps it and clips notes to it. No bars and no numbers: a meter is not shown as a bar at the table, the rule the rail already keeps for the player's own meters, and a villager's counts are not the player's to read off a gauge.

- **Hungry.** The word HUNGRY in a band of the office's dark ink, stamped on the photograph's top left corner under the clip's foot, inside the card's rule (`OfficeStamp.band`, as the reeducation stamp). The first render had a round stamp of an empty bowl half off the photograph; the eighteenth render showed it read as a ring with a bar in it, and the struck one as a no-entry sign, while the two marks with a word read at a glance, so the bowl gave way to the word.
- **Starving.** STARVING in the same ink, boxed in a second rule (`OfficeStamp.boxed`), and the photograph drained under a wash of dark paper (`DeskTop.mark_drain`): less colour, a little darker. Grayscale tells it from hungry by the box and the word.
- **Watched.** A slip of the office's paper clipped across the photograph's foot, lettered "Under review".
- **Marked.** The vermilion stamp of a lie caught (the seal ink the audit slip's caught verdict is in, `ScreenKit.SEAL`) across the card's bottom left corner, lettered "Reeducation", in place of the slip. Vermilion is spent on nothing else here.
- **Where.** Every mark lies over the photograph and the card's margin beside it, in the portrait's pixels (`DeskTop.mark_ration_at`, `mark_ration_tilt`, `mark_slip`, `mark_band_corner`, `mark_band_tilt`). The portrait is the same size at every text size (`SeatPanel.PORTRAIT_BOX`), and nothing else on the card stands in its column, so no mark reaches the name, the cards left, the role or its placard, the fan and its eye, or the speech scrap, at any text size, in either window. The hunger stamp takes the top corner and the watch mark the foot, so a household can carry one of each, and nothing gave at Largest. The marks are art that holds a letter, so their words keep their size (14 px, TextSize's least, `DeskTop.mark_type`) at every text size (ADR 0034).
- **One source.** `OfficeStamp` draws the office's stamps: the band with its word, now also Confiscation's on the notice board, the round stamp and the strike through it. The ink never prints whole: paper shows through where it did not take, more with each corruption stage (`BowlGrime.wear()`), and it fades a little. The slip is the village's worn paper (`CampaignPaper.scrap`) under the store's clip (`RailSlip.clip`).
- **When.** A mark is stamped on (`UiMotion.stamp`) as the event that causes it plays: the hunger stamp with the split's `VILLAGER_HUNGER`, the slip or the stamp with the audit's `VILLAGER_DENOUNCED`. A mark that no longer holds is lifted at the same moment, a short fade. With reduced motion, on a replay or when the cards are set from the run, a mark is simply there. A household that sits down carrying a state has its marks from the start of the round (`TableSeatRow.show_marks`).
- **Words.** Hovering a mark gives one line of what it means and does; the dossier's page for a seated family gives the same lines for the marks its card carries now. Keyboard focus does not reach the marks: the table's focus ring holds its controls only, and the dossier, which the keyboard reaches through the menu, says the same.
- **Not on the player's seat.** The player's meters are the rail's.
- **The arrival.** Its run seats no village, so its seats carry no marks and no authored step makes one.

## Considered and not taken

- **A bar for each villager's counts.** Two gauges on each seat card is a second rail at the top of the desk, and it reads the counts to the player as numbers, which the marks deliberately do not: a household is hungry or not, watched or not.
- **Portrait variants for each state.** Sixteen families and their youth, each in up to four states and the corruption stages: art the project does not have, for a sign a drawn mark gives.
- **A hidden state with no sign.** What there was. A rule the player cannot see is not a punishment they can weigh.
- **The player's caught-lie row for villagers as well.** Seventeen caught lies to reeducation: it never happened.

## Consequences

- A caught villager loses its share (ADR 0047), goes hungrier and is watched; caught again in the Quota, it is sent away at the Quota's close. The player sees each step on its card.
- The loop, read from the numbers. Per split with the audit's one face in six:
  - An honest player beside an honest villager (High honesty): equal claims, the villager is fed, -10.
  - Beside a villager of Low honesty: it lies 70% of the time; uncaught it is paid more than its fair share and fed; caught (about 12% of its claims) it takes +25. Expected about -6 a split: it stays fed. With an informer seated (two faces), about -2.
  - With the player as landlord, both villagers claim and the honest one is shorted by the other's uncaught lie: about +4.5 a split for it. A run that holds the seat for many rounds beside a liar makes its honest neighbour hungry; hungry, it claims more, the two claims come closer, and both are fed again. The loop corrects itself.
  - A player who over-claims every split shorts every villager peasant beside it: about +11 a split, hungry within four splits and starving within seven, inside the first Quota or two. That is the rule working: the cost of the player's lie lands on a neighbour, in view.
  - Every villager starving by the second Year comes only from a player who lies at nearly every split. If an honest player's runs show it, `villager_short` (15) is the first number to turn, down to 10; then `villager_fed` up to 15.
- The balance harness must still show mixed above private above collective above zero. Collective never takes the seat and claims the truth, so its neighbours stay fed and their claims are as before: collective should not move. Private claims the most it can: its neighbours go hungry and claim more, so its share falls when it is not caught, and they are caught more often, which pays it the whole pool when it is not caught too. Expected: private falls a little; mixed, which lies only while one face audits, moves little. Reeducation now happens after two caught lies, so the table changes families more often and fresh families come with no hunger. Not run here; if the order breaks, `villager_short` is the first number to turn.
- `tests/unit/test_villager_states.gd`, `tests/integration/test_villager_hunger_run.gd` and `tests/integration/test_household_marks.gd` hold the rows, the bands, the honesty, the starvation, the reeducation and its return, the saves, the marks on the card and the words.
