# ADR 0046: The table is a desk under glass

- Status: Accepted (2026-12-04)

## Context

The table is where the player spends nearly all their time. It was a good poster with flat panels floating on it, so the play area read as interface laid over a picture. [ADR 0044](0044-the-store-is-a-room.md) was written for a room: a wall that stretches, objects on a shelf or a rail, and a door to leave by. The table is seen from above, has no wall and no door, and its controls are pressed every few seconds where the store's are pressed a few times a visit. The table keeps ADR 0044's five rules and changes five particulars.

Options considered:

- Keep the poster and paint better panels: rejected, because the problem is interface laid over a picture.
- A room round the table seen from a chair: rejected, because cards would need perspective and the hand needs the room it has.
- A brigade office desk seen straight from above, with the poster pressed under its glass: chosen. Office desks of the time had a glass top with papers and photographs pressed under it, and a desk seen from above holds everything the table holds, flat and at full size.

## Decision

**Objects and controls.** A worn wooden desk fills the screen with a low rack along its far edge. Left to right on the rack: a calendar block whose leaf carries the Year, Quota and round line; the Quota, Famine and Denunciation gauges, each a paper strip in a brass holder (a grain sack by Famine, a suggestion box by Denunciation); the coupon booklet (`CouponBooklet`); and at the right end the keys on a hook, which are Menu. On the glass lie the two villagers' registration cards with the trick between them. The ledger lies open on the wood with a pencil in its gutter, the hand along the near edge, and at the player's right hand the controls, each an object on the store's label: the stamp on its pad is Play (the largest), the mug is Pass, the seed dish is Sit out, the spectacles are Hint, the tile is Sort and the booklet is Rules. While bidding, Call and Grab take the stamp's place.

**Five changes from the store**

1. **Under the glass is what the office tells you; on it is what is in play.** The poster, the brigade notice, the line naming the player's role and the Brigade roster (`BrigadeRoster`) are pressed under the glass: no shadow, and the glass's sheen passes over them. The cards, villagers' places, Campaigns under a paperweight, the ledger and the controls lie on the glass or wood with a contact shadow and no sheen. `TableDesk` lays them in that order.
2. **The poster stays whole, with its stages.** It is drawn only inside the glass (`DeskPoster`), covering it about its middle, so its sun and the peasant's face stay inside the glass on both screen shapes. Corruption stages and dread layers keep their registration with it (`DreadDressing.lay_on`).
3. **The glass is drawn, and wears** (`DeskGlass`): a bevel, brass corner clips, chipped corners and a faint sheen in two bands, with the lamp's shadow on the wood outside it. It clouds and scratches with corruption and cracks from its corners past a wear of 0.6. It is a sheet the size of the desk with no frame, so it is not mistaken for the Glass Walls rule's pane over the hand (`GlassPane`).
4. **There is no door.** Menu is the keys on their hook, which swing on hover and focus, and opens the menu over the desk.
5. **What is pressed every few seconds answers at once.** Play, Pass and Sort send their command on press, not release, and their motion takes under a quarter second (`DeskTop.press_time`). Hover and focus show the other picture, with the gold glow behind the object in its own shape (`RoomGlow`).

**Layout.** The desk is one painting cut in three: the rack hangs from the top, the near edge stands on the bottom, and only the plain wood beside the glass stretches. A taller viewport shows more wood and moves nothing else. Where things lie is data (`DeskTop`, `data/ui/desk_top.tres`). Parts are cut by `tools/cut_store_parts.py` from `tools/table_parts.json`. The lamp's darkness is in `data/horror/horror_config.tres`: low at stage 0 and growing with the corruption layers.

**The grid.** The board has one grid, written in `DeskTop` and read through `TableDesk.centre_x`, `left_line` and `right_line`; `tests/integration/test_desk_grid.gd` holds it at every text size in both windows.
- The glass is `DeskTop.glass`; nothing lies within 8 px of a corner clip.
- The centre line is the glass's middle. The seat gap, trick, kitty, Split the Commons, audit slip, callouts, tutor slip, Cadre board and household notice centre on it. A play's cards centre on it, varying only in height and turn.
- The outer lines stand `DeskTop.margin` inside the glass edges. The left seat card, Campaign leaflets, brigade notice and role strip meet the left line. The right seat card, rules slip and prompt's slip meet the right line.
- Pieces meet a line by their painted pixels, not their boxes (`TableDesk.meet_line`, `ArtSilhouette`), because the clear margin of art differs between pictures.
- Every thing on the rack centres on one line (`DeskTop.rack_face`, `RackLine.rail_line`) with one gap between neighbours' paint (`rack_gap`). Menu ends on the painted shelf (`DeskTop.shelf_face`, `RackLine.menu_end`). `RackRow` shares the spare room between even gaps; the Quota's bar gives width first. In the arrival, Skip stands in the row before the keys; on pages with no rack it holds the top right corner (`RackLine.page_corner`).

**Labels lie under their things.** On a desk seen from above the object lies over its label (`PropButton`'s `under`), and the two are one target. A refused command's words fade to `ActionBar.REFUSED_INK`, which keeps readable contrast.

**Motion.** Pictures stay for hover and focus, and each object also moves as itself when used. A motion never blocks its command or the next press: the command is sent first, and a press during a motion sends again where the game allows it and restarts the motion. Nothing idles. Under reduced motion each control shows its end state at once.

| Object | Motion |
| --- | --- |
| Stamp (Play, Call, Grab) | Lifts, tilts, comes down, squashes on the pad, throws ink flecks |
| Mug (Pass) | Lifts, tips, sets down |
| Spectacles (Hint) | Unfold and lift; stay open while the hint's cards are selected |
| Booklet (Rules) | The cover lifts and the spread grows out of its place |
| Tile (Sort) | Turns on edge and shows the next face |
| Seed dish (Sit out) | Pulled toward the player while sitting out, pushed back after |
| Keys (Menu) | Two damped swings |

A motion is a pose as a function of its clock (`ThingMotion.pose(kind, t)`, a `ThingPose`), played by a `ThingMover` that a test or the walk can hold at any point. A control draws its object under the pose (`PropButton.play` and `hold`). Loose objects that are not controls (paperweight, pencil, grain sack, suggestion box, calendar leaf, coupon booklet) answer a click with a short motion and nothing else (`DeskToy`); they take no focus and send no command. The Sort tile shows the sort in force ("A K Q" for rank, "7 7 7" for groups, the four suits for suit; strings `sort.tile.*`, `TileInk`).

**Focus and glow.** A control that is off never glows (`RoomGlow.lit`). While a tutorial step calls a control, no other plate glows for the hand, only for the focus (`RoomGlow.steer`). The glow falls off smoothly to nothing at its reach with no visible tiers (`GlowFalloff`).

**A villager's place.** A registration card with the portrait under a bulldog clip, the name, the count of cards left with a fan of card backs (at most seven), and a role line. Its border never changes: the turn is the gold glow behind it (`TurnMark`). The landlord's card has a wooden LANDLORD placard hanging from the clip. What a villager says is on a torn scrap tucked under the card's foot, sized to its words (`SeatSpeech`); a line never takes more than two lines, and a longer one is set smaller, never under Standard. Both cards keep the role row's band whatever they hold, so their rows stand level.

**The ledger** (`LedgerRules`). Its rules are inked from the ledger's own lines at every text size (`tools/unrule_page.py` paints the page's printed rules out), so words never sit across them. Scores are right-aligned by the ink of their last figure. Where the full "COMMONS POOL" head does not fit, the head is "COMMONS" (`ledger.commons_short`). A line the plot swap's sheet would cut is put out while the sheet is up (`LedgerRules.cover`), so a row is shown whole or not at all.

**The Rules booklet.** Opened from the booklet among the controls, it lies open on the darkened desk as a two-page spread with a spine, with one measure per page, one body size and even leading. Three parts, each starting on a fresh spread and reached by name in a running head (`RunningHead`): the hand types as a table with the rank order, how a round goes (every line true of `core/`), and what is in play now with the scoring words. Pages turn by mouse, left and right or page keys, the pad's shoulders, or a turned-up corner at each page's foot (`PageCorner`, at least 56 px). A part longer than its pages gains a spread (`BookletFlow`); type is never drawn smaller. The red cover, stacked edges and pages are cut round at their outer corners (`PaperCut`, `BookletPaper`), and the spread grows out of the booklet (`BookletRise`).

**Meters.** The gauges use `MeterStrip`, with the fill inked dark enough to read at small values (`DeskTop.meter_inks`) and ticks at the bands (25, 50, 75). `MeterMemory` keeps what the table last showed of each meter for the run, so a change made away (in the shops, or Resentment folding into Denunciation at a Set's end) fills in when the table opens again. A fresh table, new run or loaded save shows the value at once. When a shown meter changes at the table, a small paper ticket (`MeterTicket`) with the signed amount hangs from the meter's holder, drifts down and fades.

**The round's result waits.** The WON or LOST banner ([ADR 0047](0047-a-round-has-stakes.md)) stands until the player lets it go, after `MotionPresets.result_least_read`: a click or tap, or the confirm action. A third line names the key or pad button. `ResultBanner` covers the table while it waits, so the click picks no card or button; Escape still opens the menu. `EventPlayer.waits_for` holds the event queue meanwhile, and `go_on_after` resumes it after the banner leaves. Replays and skips show no result to wait on. Every other call-out keeps its timing.

**The arrival's tutor slip.** `TutorialSlip` is the speech scrap's paper with Wang's face (`ClipPortrait`, also used by the seat cards) and a brass "Got it" plate. It grows down, covers no seat card, open sheet or control, and in the shops keeps clear of every plate and board (`StoreTutorial`). A step lights its target with the target's own glow (`RoomGlow.call_out`); a target with no glow of its own is lit by `TutorialGlow`, in a deeper amber where it lies on cream paper. Two lights are never lit at once. "Got it" takes the focus while a follow-up shows. While the Rules booklet is open, Skip dims and cannot be pressed. In the shops, the head row's rails stop short of Skip (`StoreTutorial.skip_corner`, `StoreRoom.skip_clear`).

**The role strip stands down while a card is chosen**, since raised cards cross it. The role is still told by the seat cards and the ledger's heads.

**When it does not fit.** The prompt's slip grows up, never down (`DeskTop.prompt_width`; it narrows to its longest line, `WordBox.narrow`). A written sum gives its total a line of its own (`SumLines`). The booklet gains pages. Nothing is set smaller than Standard to make room.

## Consequences

- `art/STYLE.md` and `docs/UI_LANGUAGE.md` describe the table as a page built as objects under and on its glass.
- The HUD's meter and coupon icons are gone; the sack, the box and the booklet stand for them.
- `table_screen.gd` stays under 400 lines: the desk's layout is `TableDesk`, the seats' row `TableSeatRow`, the pace `TablePace`.
- Tests: `tests/integration/test_desk_layout.gd`, `test_desk_motion.gd`, `test_desk_controls.gd`, `test_desk_grid.gd`, `test_table_desk.gd`, `test_table_worst_case.gd`, `test_role_strip_stands_down.gd`, `test_result_waits.gd`.
- Rejected: the Rules booklet on the rack beside the keys (the controls hold six objects at the largest text); opening the booklet on the part the player is in (nothing picks one part plainly).
