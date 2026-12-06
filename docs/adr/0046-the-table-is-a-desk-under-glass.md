# ADR 0046: The table is a desk under glass

- Status: Proposed, 2026-12-04. The owner asked for the table after the store ([ADR 0044](0044-the-store-is-a-room.md)) and the title ([ADR 0045](0045-the-title-is-its-poster.md)) and judges it by its frames; the detail below is the agent's.
- Scope: the table screen, the Rules booklet it opens, and what any later page laid on a desk keeps to. It keeps ADR 0044's five rules and changes five of its particulars, each for a reason the store did not have.

## Why this needs a decision

The owner played the build on 2026-11-29: "the play area is UI and belongs in the rework". The rules sheet "feels cramped and badly set", the Brigade roster "sits awkwardly on the table" for something that happens slowly, and a villager's seat card should not change its border. The table was a good poster with flat panels floating on it, and it is where the player spends nearly all their time.

ADR 0044 was written for a room: a wall that stretches, things that stand on a shelf or hang from a rail, and a door to leave by. The table is seen from above. It has no wall and no door, and its controls are pressed every few seconds, where the store's are pressed a few times a visit.

## Options

1. **Keep the poster and paint better panels.** Rejected: the owner's complaint is that the play area is interface laid over a picture.
2. **A room round the table, seen from a chair.** Rejected: the cards would have to be drawn in perspective or read as laid on the screen, and the hand needs the room it has.
3. **The brigade office's desk, seen straight from above, with the poster pressed under its glass.** Chosen. Chinese office desks of the time had a sheet of glass on top with papers and photographs pressed under it. Seen from above, a desk holds everything the table holds, flat, at the size it has now.

## Decision

**The thing and its control.** The worn wooden desk fills the screen, a low rack along its far edge. Along the rack, left to right: a calendar block whose leaf carries the Year, Quota and round line; the Quota, Famine and Denunciation gauges, each a paper strip in a brass holder with its bar inked on the paper, the grain sack by Famine and the suggestion box by Denunciation; the coupon booklet with the balance (`CouponBooklet`, the store's); and at the right end the keys on their hook, which are Menu. On the glass along its top lie the two villagers' registration cards with the trick between them; the ledger lies open on the wood at the right with a pencil in its gutter; the hand lies along the near edge; and at the player's right hand the controls are things with their words on the store's label: the stamp on its pad is Play, the largest; the mug is Pass; the seed dish is Sit out; the spectacles are Hint; the tile is Sort; the booklet is Rules. While bidding, Call and Grab take the stamp's place and Pass keeps the mug.

The five changes:

1. **Under the glass is what the office tells you; on it is what is in play.** The poster, the brigade notice, the line that says what the player is this round, "Household under review" and the Brigade roster are pressed under the glass: no shadow, no pin, and the glass's sheen passes over them. The cards, the villagers' places, the Campaigns under a stone paperweight, the ledger and the controls lie on the glass or the wood, each with a contact shadow, and the sheen never passes over them. `TableDesk` lays them in that order, so what is under the glass always draws below what is on it.
2. **The poster stays whole, with its stages.** The poster the table has always had is drawn only inside the glass, covering it about its middle from its own paper inside its painted frame (`DeskPoster`), so its sun and the peasant's face stay inside the glass on both screen shapes. Every corruption stage and dread layer it has keeps its registration with it: the chairs and the gilt are set in the poster's own pixels and move with it (`DreadDressing.lay_on`). Nothing about what the poster shows, or when, changes.
3. **The glass is drawn, and wears.** A thin bright bevel, chipped corners and a faint sheen in two leaning bands, drawn in code (`DeskGlass`). Under the grime helpers it clouds, takes more scratches and, past a wear of 0.6, cracks from its corners. It is a sheet the size of the desk with no frame, so it is never taken for the Glass Walls rule's pane over the hand (`GlassPane`), which keeps its wooden frame.
4. **There is no door.** Nothing on the table leaves: Menu is the keys on their hook, which swing on hover and focus, and opens the menu over the desk as before.
5. **What is pressed every few seconds answers inside a tenth of a second.** Play, Pass and Sort send their command on the press, not the release; the stamp comes down on its pad, the mug is set down and the tile turns over in 0.08 s (`DeskTop.press_time`). Nothing waits on the answer. Hover and focus show the other picture, as ADR 0044 has it: the stamp lifted, the mug tipped, the spectacles open, the booklet's cover lifted, the keys swung, with the gold glow behind the thing in its own shape (`RoomGlow`).

**One painting, two heights.** The desk is one painting cut in three: the rack and its shadow hang from the top, the near edge stands on the bottom, and only the plain wood beside the glass stretches between them. A 1920x1200 viewport shows more wood under the glass and moves nothing else. The glass, the poster and every piece keep the place they have at 1920x1080. Where things lie is data (`DeskTop`, `data/ui/desk_top.tres`), as `StoreRoom` is the store's.

**Labels lie under their things.** On a shelf a label stands beside its thing; on a desk seen from above the thing lies over the top of its label (`PropButton`'s `under`). Thing and label are one target. A disabled control takes the store's spent label.

**A villager's place.** The registration card with the portrait under the store's bulldog clip, the name, the count of cards left and its fan of card backs, and the role line. Its border never changes: the turn is the gold glow behind the card in its shape (`TurnMark`). The landlord's card has the wooden placard hanging by its string from the clip over the portrait, lettered LANDLORD in the engine's type; it comes down when the seat is open again. What a villager says is on a torn scrap tucked under the card's foot, and a bid's words go once the roles are set.

**The Rules booklet.** Opened from the booklet among the controls, it comes up from there in 0.2 s (a cut under reduced motion) and lies open on the darkened desk as a two-page spread with a spine: one measure a page, one body size, one heading size, even leading. Three parts, each starting on a fresh spread and reached by its tab: the hand types as a three-column table (name, an example, Rate) with the rank order; how a round goes, every line true of `core/`; and what is in play now with the scoring words. Pages turn by mouse, by the left and right or page keys, and by the pad's shoulders. A part longer than its pages gains a spread; the type is never drawn smaller.

**When it does not fit.** The prompt's slip grows up into the glass, never down. The booklet gains pages. Nothing is set smaller than Standard to make room for a thing.

## Amendment, 2026-12-05: the things move

The owner asked for real motion: a swap between two pictures is not enough. The pictures stay for hover and focus, and each thing now also moves as itself when it is used. No motion blocks its command or the next press: the command is sent first, and a press during a motion sends again where the game allows it and starts the motion over. Nothing idles; nothing moves until it is touched or used. Under reduced motion each control shows its end at once and no toy moves.

| Thing | Motion | Time |
| --- | --- | --- |
| Stamp (Play, Call or Grab, Play on) | Lifted 40 px and tilted, comes down, squashes on the pad, its label jolting 4 px, throws red ink flecks, settles | 0.22 s |
| Mug (Pass, also while bidding) | Lifted 20 px, tipped, set down with a settle | 0.35 s |
| Spectacles (Hint) | Unfold and lift toward the hand, and stay open while the hint's cards are the selection | 0.2 s each way |
| Booklet (Rules) | The cover lifts and the spread grows out of the booklet's place; closing runs it back and the cover drops shut | 0.2 s each way |
| Tile (Sort) | Turns about its long axis, its height closing to nothing and opening on the other face, with a hop | 0.18 s |
| Seed dish (Sit out) | Pulled toward the player while the player sits the trick out, pushed back when the turn returns | 0.2 s each way |
| Keys (Menu) | Two damped swings on their hook | 0.5 s |

The loose things that are not controls answer a click or a tap with a small motion and do nothing else: the paperweight rocks, the ledger's pencil is tapped, the grain sack is squeezed and a few grains fall and lie by it (none once Famine is in its top band), the suggestion box rattles (harder once Denunciation is in its top band), the calendar's leaf lifts and falls back, and the coupon booklet's cover riffles. Each is under 0.5 s, ends exactly where it began and never loops. A toy takes no focus, shows no glow and sends no command, and a card or control over it is hit first. So that nothing unseen covers a toy, a villager's scrap takes a click only while its line is still typing out (a click there finishes it), and the ledger's lines take none but the Commons heading's.

A motion is a pose as a function of its clock (`ThingMotion.pose(kind, t)`, a `ThingPose`: moved, turned and squashed about a pivot, the face shown, the flecks' flight), played by a `ThingMover` that a test or a walk can hold at any point. A control draws its thing under the pose (`PropButton.play` and `hold`); a toy (`DeskToy`) turns and squashes its own node, which a container leaves alone. The booklet's spread is `BookletRise`. No new sounds come with the motions.

The stamp's mark on the ledger was left out: the ledger lays its plays as words, and a mark would need its own place on the page.

## Amendment, 2026-12-05: the look, corrected after the first render

The first cloud render (`playtest/table-1`) showed a desk that read as black, a flat booklet and things over one another. The corrections, each held by a test where it can be (`tests/integration/test_desk_layout.gd`, `test_desk_motion.gd`, `test_table_desk.gd`):

- **The lamp lights the desk.** The lamp's darkness was 0.94 at stage 0, which blacked the wood out. It is now 0.08 clean and grows with the struggle and the corruption layers (`data/horror/horror_config.tres`), so the wood stands in its light at stage 0 and falls to about a third by stage 9.
- **The glass is held down.** A code-drawn brass clip at each corner, tarnishing with the stage, a lighter 2 px bevel along the top and left edges where the lamp catches it, and its shadow on the wood outside it (`DeskGlass`). A painted clip can replace the drawn one later.
- **The booklet is a booklet.** A red cloth cover shows round its pages, the pages' edges are stacked under them, the fold is shaded and the pages are the game's paper (`BookletPaper`). Its index tabs stand on the cover's top edge and run down over it (`IndexTab`). Close is a plate like the controls', on the wood under the book; it does not rise with the book, so it is on the screen from the first frame. The pager is a turned-up corner at each page's foot, at least 56 px (`PageCorner`); where there is no page to turn to, the corner lies flat and shows a faint arrow. The page count stands at the left page's foot. Each spread uses both pages (`BookletFlow`): the hand types face the rank order and the ranks, chains, Bomb and Rocket; how a round goes runs across both pages, broken at the paragraph that leaves them nearest one height; what is in play faces the scoring words. No page at the default text is under a third full: when what is in play is short, the scoring words start under it and run onto the right page. The rank order holds its top two ranks together, so the top one never stands alone on a line.
- **The placard is clear of the face.** It is tacked to the card in the role line's place, right of the portrait, and the role line steps aside while it is on; a word flashed on the role line shows in its place for its moment.
- **The pencil is clear of the ledger's words** in every pose of its tap at every text size: it lies on the ledger's spine.
- **The controls are one grid.** Two columns by three rows, every label the same paper and size, each row's labels on one line, each thing centred over its label with its foot 6 px above it, the rows as tall whatever is shown, so nothing moves when the dish comes or the spectacles go. A refused command keeps its label and fades its words to 45% ink. Only the control with the focus glows; the hand's glow gives way to it. The Sort tile carries "A K Q" on its plain face and the four suits on its banded one (`TileInk`).
- **The paperweight holds the first Campaign leaflet by its top right corner**, at least half on the paper and off its words, smaller where the words leave less room.
- **A villager's scrap is as wide as its words**, 120 px at least and the card's width at most, its words at least 12 px inside every edge. It lies over the card's foot, across the red rule and clear of the portrait and the card's words, not under it: tucked under, with its words 12 px below the card, it stood 18 px lower and pushed the Campaign tray off its heading at Standard and over the strip at the largest text.
- **The fan shows at most seven backs, 9 px apart**, each with its dark edge.
- **The motions are bigger.** The stamp rises 40 px and tilts about 14 degrees before it strikes, its label jolts 4 px with the blow, and it throws seven flecks 5 px across. The mug lifts 20 px as it tips. The keys' first swing is about 18 degrees, the paperweight's rock about 8. Every motion ends on the thing's rest to the pixel.
- **The left stack is even**: 12 px from the Campaign leaflets to the brigade notice and 12 px from the notice to the strip, and the notice's words stand in its middle, at least 14 px inside its printed rule on both sides. The notice is 336 px wide, short of the trick, and 18 px of paper above and below its words. The tray keeps 12 px over the notice (`TableColumns.NOTICE_GAP`), so at the middle text size with nothing armed the notice is taken down a size sooner than before.
- **The trick's cards** stay at 0.8 of a hand card's width, inside the trick's box, with their shadow on the glass; larger, they leave the score tally too little room over the hand.

## Amendment, 2026-12-05: the second render

The second render (`playtest/table-2`) showed controls that did not say what they did and a few things off their paper. The corrections, held by `tests/integration/test_desk_controls.gd`, `test_desk_layout.gd`, `test_desk_motion.gd` and `test_table_worst_case.gd`; they replace what the first amendment says of the same things:

- **The Sort tile shows the sort in force.** Its plain face carries "A K Q" while the hand is sorted by rank and "7 7 7" while it is sorted by groups, its banded face the four suits while it is sorted by suit, and its label names the same sort; the letters are in the string table (`sort.tile.rank`, `sort.tile.groups`). A rebuilt table keeps the sort and its face; a resumed one opens sorted by rank and says so. It turns on edge through a band 10 px thick (`ThingMotion.TILE_EDGE`), the old face before the edge and the new one after, and stands at rest to the pixel at the end. The walk holds it at rest, on edge and at rest again after a real press; the first render's frames held it a quarter and three quarters through, where both faces are the old one, so its test saw only that the motion ended at rest.
- **Focus glows, refused or not**, so the keys and the pad never lose their place on a refused Play. The hand alone lights only a control that is not refused.
- **A refused command's words are at 72% ink**, about 4.9:1 on the label's paper against 10:1 for a ready one (`ActionBar.REFUSED_INK`); 45% was 3:1.
- **A villager's scrap is tucked under the card's foot again**, its top 10 px under the card, so the card's border and rule are whole. Its words are centred, the first line's capitals 12 px under the card, the last baseline 13 px over the torn edge, 14 px of paper beside them inside the torn edges, and the scrap is as tall as its lines (`SeatSpeech.scrap_rect`, its margins from the font's own capitals, `WordBox.cap_drop`). A line still never takes more than two lines: a longer one is set smaller, never under Standard, so there is no three-line scrap.
- **The left column makes room for it.** The Campaign tray shows no heading at the table, since each leaflet says Campaign, and its leaflets rest 12 px over the notice where the seat leaves the room, keeping their place when one is armed. Where even the notice taken down and the seat's intel at Standard leave the tray short, the left seat's words are set smaller, never under Standard, and then, with nothing armed, the tray gives up the room it keeps over its leaflets for a lift. Arming one takes the room back. Under the right seat the taller seat leaves the rules slip less room, so it fits its type down a case sooner at the largest text. In the arrival, where Wang's slip stands over his seat beside the claim sheet, his scrap is put away, since it would show half under the slip.
- **The placard stays inside the card's rule**: its top 6 px under the count's baseline, at least 4 px inside the rule. Where that leaves too little room it is squashed down to 0.78 of its painted height, its word not smaller, then the name and count rows rise up to 6 px, then the role line under it stands taller, so the card does.
- **The prompt's slip has even room**: 14 px beside the words, 12 px from its top to the capitals and from the last baseline to its foot, inside the slip's torn edges, and as tall as its one to three lines (`DeskTop.prompt_edge`, `prompt_gap`).
- **The keys swing wider**, 0.45 radians first (`ThingMotion.KEYS_REACH`), so the lowest key's tip moves about 24 px aside at the held frame, their furthest. **The spectacles lift 12 px** as they unfold, so with the taller open picture their top rises about 22.
- **The walk's Play frame plays a legal play.** It asks the rules for the legal plays and picks the first whose cards light Play, and fails when Play stays refused on every one. The page was right: the old walk tried lone cards against a straight.

## Amendment, 2026-12-05: the strip stands down while a card is chosen

The raised cards and their ticks crossed the strip that says what the player is, and the left column has no room to lift it clear. While one or more cards of the hand are chosen the strip is not shown; when none is, it is back. The role is still told by the seat cards (the placard, "YOUR TEAMMATE") and the ledger's heads. It fades with a few pixels' slide toward the hand at the choosing's pace (`MotionPresets.select`, `DeskTop.you_stand_down`), at once under reduced motion, and takes no clicks. Only a chosen card does this; bidding, the sheets and the other seats' turns do not (`test_role_strip_stands_down.gd`).

## Options not taken

- **The Rules booklet on the rack beside the keys.** The brief allowed it if the controls could not hold six things at the largest text; they can, two columns of three under the ledger, so it stays with the others.
- **Opening the booklet on the part the player is in.** Nothing the player does picks one part plainly, so it opens on the first.
- **Ruled ledger lines.** The page's painted rules do not keep to the ledger's line pitch at every text size, so the page is cut plain and the lines stand on its paper.

## Consequences

- `art/STYLE.md` and `design/UI_LANGUAGE.md` note the table as a page built as things, under and on its glass.
- The HUD's meter and coupon icons are gone; the sack, the box and the booklet stand for them, and nothing else showed them.
- `WallRoster` is now `BrigadeRoster`: it lies under the glass, not on a wall.
- `table_screen.gd` is under 400 lines: the desk's layout is `TableDesk`, the seats' row `TableSeatRow`, the pace `TablePace`.
- The table's parts are cut by `tools/cut_store_parts.py` from their own data file, `tools/table_parts.json`, and staged as the store's are.
