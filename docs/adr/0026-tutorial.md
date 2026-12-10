# ADR 0026: The arrival: a tutorial that is played, not read (P4.15)

- Status: Accepted, 2026-11-15, by the agent under the design authority ADR 0021 records. The owner judges by playtest, and the "about 10 minutes" check in the checklist is theirs.
- Scope: when the tutorial is offered, how it is scripted, every move of both rounds, what each step says, the one-time tooltips in real runs, and what it may write.

## Why this needs a decision

The checklist says what the tutorial must cover and that the player acts in every step. It does not say how a scripted round sits on an engine built for seeded deals and thinking bots, what the moves are, or what the steps say.

## How it is built

- **A third kind of run.** `RunIdentity` gains the kind `TUTORIAL` beside full and demo. A tutorial run is never saved and never writes the profile: no memory, no corruption, no finished run, no generation. Finishing or skipping it is what writes the profile's first save, with the tutorial marked seen.
- **Everything is authored.** The run has a fixed seed. Each round deals a fixed order of the 54 cards through `Dealer.deal_in_order` (seat 0's 17 cards, seat 1's, seat 2's, then the kitty). The villagers' bids, plays, passes and claims come from lists kept as data, and so do the faces the audit dice show. The Quota has two rounds, a target they cannot reach, no debuff ladder, and 10 starting coupons. All of it is data.
- **Scripted villagers** answer through the same `Bot` methods the loop always calls for a bid, a play and a need. A scripted move that is not legal when its turn comes is a bug: the scripted test fails on it and on any refused bot action.
- **Steps.** A step names one action the player must take (a bid, an exact set of cards, a pass, a need to declare, a button), what to highlight, the line that prompts it and the line that follows it. The table accepts only that action. Anything else does nothing and the prompt pulses once. Steps are data; one small controller in the game layer walks them.
- **Skip.** A "Skip" button is on every tutorial screen. It asks once, then goes to the title.
- **The speaker.** Wang, the neighbour from the next house, says every line, on a paper slip with his portrait beside the thing it points at. Each slip is at most two sentences.

## When it is offered

Whether a profile save exists is read once, when the app starts, before anything can write one. With none, after the content note (and after the surname step once P4.17 adds it, which keeps the surname in hand and does not write the profile itself): one page, "Arrival", with **Sit in** and **Skip**. Quitting part-way leaves no profile, so the page is offered again next time. Finishing leads to run setup for the first real run; skipping leads to the title. The title gains **Replay the arrival** (in Settings until 2026-11-24), which ends at the title.

## The script

Seats: the player is seat 0, Wang seat 1, Zhao seat 2, as in the demo. Play runs 0, 1, 2. The landlord leads, and after two passes the last player to play leads.

**Arrival page.** "The cart leaves you at the brigade office. Wang from the next house says there is a game tonight, and you should sit in."

### Round 1: a peasant, with Wang, against Zhao

The player's 17 cards: a 9; 10 J Q K A; a pair of 5s; four 3s; three 4s and a pair of 6s. Bold moves are the player's steps.

| Trick | Moves in order |
| --- | --- |
| Bid | Wang passes. Zhao calls. **Player passes (step 1)** rather than grab, and Zhao takes the kitty. |
| 1 | Zhao leads a 7. **Player plays the 9 (2).** Wang passes. Zhao plays a K. **Player passes (3).** Wang plays a 2. Zhao passes. **Player passes (4).** Wang leads. |
| 2 | Wang leads 4 5 6 7 8. Zhao plays 5 6 7 8 9. **Player plays 10 J Q K A (5).** Wang passes. Zhao passes. The player leads. |
| 3 | **Player leads the pair of 5s (6).** Wang passes. Zhao plays a pair of queens. **Player plays the four 3s (7).** Wang passes. Zhao passes. The player leads. |
| 4 | **Player leads 4 4 4 with 6 6 and is out (8).** The peasants win. |

| # | The player must | Wang says | Then |
| --- | --- | --- | --- |
| 1 | Pass on the bid | "Someone has to be landlord. Let Zhao have it tonight: pass." | "Zhao took the seat and the three spare cards. You and I are the peasants, on the same side." |
| 2 | Play the 9 | "Zhao led a 7. Play one card that is higher." | "A higher card of the same kind takes it." |
| 3 | Pass | "Zhao's king beats your 9. Pass, and let me try." | "My 2 took it." |
| 4 | Pass | "It is ours now. Pass again, and keep your cards." | "Two passes, so I lead." |
| 5 | Play 10 J Q K A | "Zhao beat my five in a row with a higher five. Yours runs higher still: play it." | "Same length, higher cards." |
| 6 | Lead the pair of 5s | "Everyone passed, so you lead. Play your pair of 5s." | "Zhao answered with queens." |
| 7 | Play the four 3s | "Four of a kind is a bomb. Play yours on his queens." | "Nothing he holds answers that." |
| 8 | Lead 4 4 4 with 6 6 | "Three of a kind can carry a pair. Play them together and you are out." | "You are out first, so our side wins the round." |
| 9 | Open the Rules sheet, then close it | "Open Rules. It lists every hand and what it scores." | "Close it when you have looked. It is always at the table." |
| 10 | Declare the true need | "As peasants, what we scored went into the Commons. Claim your household's need, and no more." | The dice roll, and the player's shows a 1. "Your die came up 1, so they checked your claim. It was true, so nothing happened." |

### Round 2: the landlord, alone

The player's 20 cards with the kitty: 3 4 5 6 7 8 9; 8 9 10 J Q K A; three 2s and a pair of 4s; a 5.

| Trick | Moves in order |
| --- | --- |
| Bid | Zhao lost round 1, so the seat is open. Zhao passes. **Player calls (step 11).** Wang grabs. **Player, the caller, grabs it back (12)** and takes the kitty. |
| 1 | **Player leads 3 4 5 6 7 8 9 (13).** Wang passes. Zhao passes. The player leads. |
| 2 | **Player leads the 5 (14).** Wang plays an ace. Zhao passes. **Player passes (15).** Wang leads. |
| 3 | Wang leads 6 6 6 with 3 3. Zhao passes. **Player plays 2 2 2 with 4 4 (16).** Wang passes. Zhao passes. The player leads. |
| 4 | **Player leads 8 9 10 J Q K A and is out (17).** The landlord wins. |

| # | The player must | Wang says | Then |
| --- | --- | --- | --- |
| 11 | Call the seat | "Zhao lost the last round, so the seat is open again. Call it." | Wang grabs. "Calling an open seat costs nothing. I had not passed yet, so I grabbed it from you." |
| 12 | Grab the seat back | "You called first, so you get the last word. Grab it back." | Resentment rises by the grab's amount. "The seat and the three spare cards are yours, and you play alone against us both. Taking it from me added Resentment." |
| 13 | Lead 3 to 9 | "The landlord leads. Start with your long straight, 3 to 9." | "Seven cards gone in one play. Neither of us can answer it." |
| 14 | Lead the 5 | "You lead again. Get rid of the 5." | "My ace takes it." |
| 15 | Pass | "Keep your 2s together. Pass." | "So I lead." |
| 16 | Play 2 2 2 with 4 4 | "I led three 6s with a pair. Play your three 2s with a pair." | "Three 2s beat any three." |
| 17 | Lead 8 to A | "We both passed. Play your last straight." | "As landlord you kept all of yours, and we paid you rent for losing. Keep winning and the seat stays yours until the Quota ends." |

### The Quota's end and the shops

| # | The player must | Wang says | Then |
| --- | --- | --- | --- |
| 18 | Press Continue on the Quota's report | "Two rounds were not enough for the Quota. Press Continue." | Famine rises. "When the brigade misses a Quota, Famine rises." |
| 19 | Buy the one Cadre on the counter | "Coupons buy help at the state store. Buy Iron Rice Bowl." | "A Cadre stays with you and works every round." |
| 20 | Go behind the store and buy the plot card | "There is another counter behind the store. Go round, and buy the card for your private plot." | Denunciation rises. "Buying privately raises Resentment, and Resentment becomes Denunciation." |
| 21 | Press "Begin your first year" | "That is all I can show you. Press the button and your first year starts." | To run setup. |

The Famine at 18 is the game's own rule for a missed Quota. The Denunciation at 20 is a scripted amount (data), because in a real run Resentment turns into Denunciation only at a Quota's end. (Until 2026-11-24 each step also showed the room for a moment as it looks at that meter's high band; see the amendment below.)

## One-time tooltips in real runs

Each shows once per profile, the first time its subject appears in a full run, as a paper slip the player dismisses. The profile's `seen` list remembers them.

| Subject | When | Text |
| --- | --- | --- |
| Private plot | The first time the plot swap is offered | "Your private plot. Before the first play you may swap plot cards into your hand, up to the number shown, and each one goes back to your plot when the round ends." |
| Debuffs | The first Quota page that lists a debuff | "From round 2, each round of a Quota adds a debuff. They stack until the Quota ends." |
| Villager memory | The first time a family that remembers the player is seated | "Families you fed, bombed or denounced remember it. The memory fades a little each run, and it changes how they play with you and against you." |

## Two existing lines this corrects

The Quota page says debuffs "apply only to you", and the table's strip is headed "Debuffs on you only". Since ADR 0023, Work-Point Audit touches every claim and Redistribution moves every hand. The Quota page's line becomes "Later rounds add debuffs. They stack until the Quota ends.", and the strip's heading becomes "Debuffs".

## Consequences

- A scripted test plays the whole tutorial with the authored inputs. It fails if any scripted villager move is refused, if any step accepts an action it did not ask for, if any slip is longer than two sentences, or if the two deals are not 54 different cards each.
- The tutorial uses the demo's two villagers, Wang and Zhao, and none of the roster.
- Iron Rice Bowl and the plot card in steps 19 and 20 are placed on the counters by the script; the tutorial's shops draw nothing else.
- The cloud playtest gains the tutorial's frames, started with a `--tutorial` flag beside `--demo`.
- P4.17's surname step must not write the profile before the tutorial ends.

## Amendment, 2026-11-20: the light and the slip's home

The owner's playtest found the hand-drawn red ring round a step's target ugly, and found Wang's slip lying over the play's sum and the score while a step taught them.

- **The target is lit, not ringed.** A gilt frame with a breathing vermilion halo hugs the button or the card itself. It swells once when it moves and stands still under reduced motion. On a play step the cards are already put up as chosen, so the light is on Play; a card the player has put down again is lit in its place.
- **At the table the slip has one home,** beside Wang's seat, over the Cadre board's slots, which are empty through the arrival. It no longer moves to each target, so it never lies on the hand, the trick, the prompt or the place the score is counted. Other screens place it beside the target as before, and while the rules card is open it stands beside the card's Close button.
- **A one-time tip stands in the middle of the screen,** or of the right half where the screen's own sheet fills the left.

## Amendment, 2026-11-24: the owner's playtest

The owner's direction from their playtest of 2026-11-24, on a large monitor.

- **The arrival teaches how to play and nothing else.** The two rooms shown at a meter's high band after steps 17 and 19, the prompt's "and watch the room" at 17 and the line "Someone saw you back there." at 19 are cut: they hinted at the hidden corruption arc, which ADR 0018 keeps from the player, and the owner found the missed Quota's room out of place and confusing. Both steps stay, so the Quota still ends and the shops still open; each meter's rise is still named in Wang's line. The board preview, its timing data and its overlay are gone with them.
- **Wang speaks of a play only once it is on the table.** The line after the player's action used to show the moment the action was taken, before the villagers' answer had played, so it told of Wang's 2 or Zhao's queens before they were laid. Now a follow-up to an action at the table waits until the table has played the run's answer out and the cards on top of the trick have landed and stopped, or until a new deal begins, whichever comes first; only then does it show and hold its beat, and the next prompt waits for that beat as before. A prompt shows on the same terms. A button's follow-up still shows at once, since nothing answers it.
- **Replay the arrival is on the title,** among its minor buttons, and shown only when the profile has finished or skipped the arrival. It is gone from Settings. As before, the replay is never saved and ends at the title, so a run in progress and the profile are left byte for byte as they were.
- **At the table the slip stands in the player's eye line,** centred on the play area's middle between the two seats, with its foot just over the trick; on a large monitor its old home, level with the seats' tops, sat too high. It never lies on the cards in play, the hand, the action column and its prompt, the ledger or the bar. While the claim sheet is up it stands just over the sheet instead; where the sheet leaves no room over it, at the larger text sizes, Wang speaks from his own seat, the slip over it between the sheet and the action column, as narrow as that room. While the rules card is open it stands beside the card's Close button, as before.

## Amendment, 2026-11-30: the seat is grabbed

The owner's playtest asked the arrival to teach what is this game's own about the landlord seat (ADR 0031): the first to call holds it, a seat that has not passed may grab it once, the caller who was grabbed from gets the last word, a grab of a held seat adds Resentment, and the landlord keeps the seat until they lose a round or the Quota ends.

- **Round 2's bidding is a grab and a grab back.** Who bids first moves round the table, so Zhao bids first in round 2 and passes; the player calls (step 11); Wang, who has not passed, grabs; and the player grabs it back with the same button (step 12, a new step), which adds the grab's Resentment. Zhao cannot be the one who grabs, having passed. Wang's lines say why the seat was open and that the grab was resented, and step 17's says the seat is kept by winning, until the Quota ends.
- **The steps from 12 on move up by one,** so the arrival has 21 and the ids keep their order in the string table and the playtest's frames. The amendments above use the numbers of their day: their steps 17 and 19 are now 18 and 20.
- **Nothing later changes.** The grab's 3 Resentment turns into no Denunciation at the Quota's end, so Denunciation still rises once, at the plot card. The black market's count of Resentment now starts at 3 and rises to 6 with the purchase; Wang's line there names no figure.

## Amendment, 2026-11-30: a held line off the table

A follow-up is held between steps and lights nothing, so off the table the layer had nowhere to stand it: it stayed where the page before had put it. Entering the store, the line on Famine stood at the Quota report's corner, grown past the screen's foot with "Got it" and over the Cadre board's heading.

- **A held line stands by what the next prompt will light** on the screen shown (`TutorialDirector.coming`), clear of it and of what the screen asks the slip to avoid, so the slip does not move when the player takes "Got it".
- **Where the screen shown has no such thing,** the slip stays where it is, moved only as far as the screen's edge asks (`TutorialSlip.keep_on`).

## Amendment, 2026-11-30: in a room the thing lights itself

The owner's playtest found the light wrong in the store: the gilt frame is a box, and the curtain with its plate is not one. A room already has a mark for "the hand is on this", a soft gold glow in the thing's own shape ([ADR 0044](0044-the-store-is-a-room.md)).

- **A thing that stands in a room is lit by its own glow,** called out by the arrival (`RoomGlow.call_out`): the curtain with its plate, any prop on the shelf, the door. It is the same glow as under the hand, drawn a second time further out and breathing, still under reduced motion. No frame is drawn round it.
- **A card or a tag keeps the gilt frame.** It is a rectangle, so the frame is its own edge in gold, and it lies on cream paper, where the glow's gold does not show (the cloud frames of 2026-11-30: the Buy tag's glow could not be found). So do the table's buttons and cards, the Quota report's way on and "Begin your first year".
- The numbers are the room's (`StoreRoom.glow_call_reach`, `glow_call_breath`, `glow_call_low`).

## Amendment, 2026-12-09: a round has stakes

[ADR 0047](0047-a-round-has-stakes.md) makes the losing side pay the winners a share of its round. Step 17's follow-up now says the peasants paid the player rent. Step 10's line keeps its one idea, the claim, so the stake is told once, where the player has just won as landlord. The authored deals, plays and dice are unchanged, and every claim in the arrival is honest, so its audit still catches no lie.
