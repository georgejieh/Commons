# ADR 0026: The arrival, a played tutorial

- Status: Accepted (2026-11-15). Revised 2026-11-30: the seat is grabbed in round 2 ([ADR 0031](0031-the-unheld-seat.md)); a round has stakes ([ADR 0047](0047-a-round-has-stakes.md)).

## Context

The tutorial must cover the rules and require the player to act in every step. A scripted round has to sit on an engine built for seeded deals and thinking bots, and the moves and the lines for each step had to be decided.

## Decision

### Structure

- **A third kind of run.** `RunIdentity.Kind` has `TUTORIAL` beside `FULL` and `DEMO`. A tutorial run is never saved and never writes the profile: no memory, no corruption, no finished run. Finishing or skipping it writes the profile's first save, with the tutorial marked seen.
- **Everything is authored, in `data/run/tutorial/`.** The run has a fixed seed. Each round deals a fixed order of the 54 cards through `Dealer.deal_in_order`. The villagers' bids, plays, passes and claims, and the faces the audit dice show, are lists in data (`tutorial_script.gd`, `arrival.tres`). The two-round Quota has a target the player cannot reach, no debuff ladder and 10 starting coupons. The shops stock only the one Cadre and one plot card the script buys.
- **Scripted villagers** answer through the same `Bot` methods the loop always calls. A scripted move that is illegal on its turn is a bug, and the scripted test fails on it.
- **Steps.** A step names one action the player must take (a bid, an exact set of cards, a pass, a need to declare, a button), what to highlight, the line that prompts it and the line that follows. The table accepts only that action; anything else does nothing and the prompt pulses once. `TutorialDirector` walks the steps.
- **Speaker.** Wang, the neighbour, says every line on a paper slip with his portrait. Each slip is at most two sentences. Text is in `data/strings/strings.csv` under `tutorial.*`. The tutorial uses the demo's two villagers, Wang and Zhao, and none of the roster.
- **Skip** is on every tutorial screen. It asks once, then goes to the title.

### When it is offered

Whether a profile save exists is read once when the app starts, before anything can write one. With none, after the content note, one page offers **Sit in** and **Skip**. Quitting part-way leaves no profile, so the page is offered again. Finishing leads to run setup; skipping leads to the title. **Replay the arrival** is on the title once the profile has finished or skipped it; a replay is never saved and ends at the title, leaving a run in progress and the profile unchanged.

### The script

The player is seat 0, Wang seat 1, Zhao seat 2. There are 21 steps over two rounds and the Quota's end. Each step is a row in `arrival.tres` with its prompt and follow-up keys.

- **Round 1, a peasant with Wang against Zhao (steps 1 to 10).** The player passes on the bid, and teaches: playing a higher card of the same kind, passing, answering a straight with a same-length straight of higher cards, leading after everyone passes, a bomb (four 3s), and a trio carrying a pair. Then the player opens and closes the Rules sheet and declares the true need. The audit die shows 1, so the claim is checked and found true.
- **Round 2, the landlord alone (steps 11 to 17).** Zhao passes, the player calls the seat, Wang grabs it, and the player grabs it back, which adds the grab's Resentment (the rules of [ADR 0031](0031-the-unheld-seat.md)). The player then plays a long straight, a single, three 2s with a pair, and a final straight to go out. Wang's closing line says the seat is kept by winning until the Quota ends, and that the losing side pays rent ([ADR 0047](0047-a-round-has-stakes.md)).
- **Quota end and shops (steps 18 to 21).** Continue on the report (Famine rises, the game's own rule for a missed Quota), buy Iron Rice Bowl at the state store, buy the plot card at the black market (Denunciation rises by a scripted amount, because in a real run Resentment turns into Denunciation only at a Quota's end), and press the button that begins the first year.

The arrival teaches how to play and nothing else. It does not hint at the hidden corruption arc ([ADR 0018](0018-escalating-corruption.md)).

### Presentation

- **The lit target.** A gilt frame with a breathing halo hugs the button or card the step asks for. It stands still under reduced motion. On a play step the cards are already chosen, so the light is on Play. In a room ([ADR 0044](0044-the-store-is-a-room.md)) a thing lights itself with the room's own glow, `RoomGlow.call_out`; cards, tags and buttons keep the frame, because the glow does not show on cream paper.
- **The slip.** At the table it stands in the player's eye line, centred on the play area between the two seats with its foot just over the trick, and never over the cards in play, the hand, the action column, the ledger or the bar. While the claim sheet is up it stands over the sheet, and where that leaves no room (larger text sizes) Wang speaks from his own seat. While the rules card is open it stands beside the card's Close button. Other screens place it beside the target. A held line off the table stands by what the next prompt will light (`TutorialDirector.coming`), and otherwise stays where it is, moved only as far as the screen's edge asks (`TutorialSlip.keep_on`).
- **Timing.** Wang speaks of a play only once it is on the table: a follow-up to a table action waits until the villagers' answers have been played out and the cards have landed, or until a new deal begins. A button's follow-up shows at once, since nothing answers it.

### One-time tips in real runs

Each shows once per profile, the first time its subject appears in a full run, as a slip the player dismisses; the profile's `seen` list remembers them. They cover the private plot (`tip.plot`: plot cards swapped in go back when the round ends), debuffs (`tip.debuffs`) and villager memory (`tip.memory`).

## Consequences

- The scripted tests (`tests/*/test_tutorial_*.gd`) play the whole tutorial with the authored inputs and fail if a scripted move is refused, a step accepts an action it did not ask for, a slip is too long, or the two deals are not 54 different cards each.
- The Quota page and the table's strip say "Debuffs" without "only you", since Work-Point Audit touches every claim and Redistribution moves every hand ([ADR 0023](0023-debuff-pool.md)).
- The surname step must not write the profile before the tutorial ends.
- Rejected: a text tutorial (the player must act in every step); a tutorial that uses real runs' random deals (the moves could not be authored).
