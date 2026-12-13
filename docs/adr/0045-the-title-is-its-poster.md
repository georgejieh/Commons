# ADR 0045: The title is its poster

- Status: Accepted (2026-11-29)

## Context

[ADR 0044](0044-the-store-is-a-room.md) was written for a room: a wall that stretches, paper to print on, parts cut from sheets and a door to leave by. The title is a poster of a crowd under a sky. It has no wall, its largest object is red cloth, two of its objects are held by painted hands, and nobody leaves a field by a door. The title keeps ADR 0044's five rules and changes four particulars.

## Decision

**Objects and controls.** The game's name is brushed on the red banner the crowd carries. New Run is the cream cloth that two of them hold up. Every other choice is an arrow board nailed to a signpost: Continue while a run is saved, the collection, the history, the arrival once it has been played, settings, credits and Quit.

**Four changes from the store**

1. **One painting, cropped, not stretched.** A sky of rays cannot stretch as a wall can. The poster covers the screen about its middle, so a taller screen crops its sides (`TitlePoster`). Where the banner, cloth and post lie is data (`TitlePage`, `data/ui/title_page.gd`), the same at every corruption stage. A test reads the three paintings (stages 0, 4 and 7, `art/backdrops/title_poster.png`) and holds them to it.
2. **Lettering on cloth belongs to the cloth.** The cream cloth keeps dark ink. The banner is red, so its name is gold, as a banner's would be.
3. **Words hang as their cloth does.** The banner sags and the cloth falls to one side, so level type reads as pasted on. The name and the cloth's words are lettered art, brushed into the painting and following the cloth. The string table still names each control for focus and screen readers. A change of wording means three new paintings.
4. **An object held by painted hands stays in the painting, and its other state is painted too.** At rest the cloth is the painting (`ClothButton`, which draws nothing). Its lit state is a second picture, the same crop painted again with light through the cloth, cut by the cloth's outline (`tools/cut_store_parts.py`, `tools/title_parts.json`). The boards are parts cut from one sheet, because their number changes.

**The name** (`TitleWord`, `RoomParts.NAME`) is gold with a dark shadow, and the later stages age the paint where it stands so the letters keep their places. It is cut into seven boxes between its letters (`TitlePage.name_letters`) and pressed in letter by letter on arrival. Under reduced motion it is drawn whole. Nothing is lettered under it. The banner carries no mark of the build.

**The cloth's words** ("New Run") are ink only, kept clear of the cloth's edge and of the holders' hands (a test measures it), and they keep their place from stage to stage. Lit, the ink is drawn darker (`TitlePage.cloth_lit_ink`). A test holds the ink readable at every stage.

**The lit cloth** is the cloth at rest, lifted lighter, keeping its folds and weave, so it reads as the same cloth with light in it. It has no halo: its lit picture is clipped to the cloth's silhouette, so no light falls on a hand, arm or the sky. Held down it is drawn in the brown of the cloth's own folds in shadow (`TitlePage.cloth_press`). The last stage's lit cloth is not bleached, so the eye and hands under it still show. Tests hold the light to the silhouette and the lit cloth to the cloth at rest.

**The boards.**
- A board draws its own words in its wood (`SignBoard`): the button's string, a step over the game's buttons, cut into the plank with a dark lip on the upper left and a light lip on the lower right. The words' colour never changes with corruption, and the wood chars and splits instead. A test holds contrast at rest, lit and held down.
- Each board sets the middle of its words' ink (`TypeInk`) on the middle of its own clear wood, measured from the painting (`TitlePage.plank_wood`). A test holds it within 2 px across and 1 px vertically at every stage, text size and window, and the playtest walk measures the same in a frame.
- A lit board has a glow in its own shape (`RoomGlow`) in the sun's light (`TitlePage.glow_color`), stays turned toward the hand with its point lifted, and is pushed level and darkened when held down.

**Answers.** One thing on the page is lit at a time. The pointer takes the focus with it, so the object under the hand is the one a key presses. No line or box is drawn round anything.

**The demo's sticker.** Only when the game runs as the one-Year demo (`App.demo`), the title carries a round street-art sticker over the sun (`DemoSticker`). The full game's title has none.
- The sheet is painted (three edits of the title paintings, `RoomParts.STICKER`): a teal field with a thick off-white border, in an ink the poster does not use, so it looks stuck on by another hand. A hard shadow lies under it. It wears with the stage: grain and a lifting edge at stage 0, faded and stained at stage 4, and from stage 7 grimy and torn along one edge so the eye in the sun shows past it.
- Its words are live type, the strings `title.demo.heading` and `title.demo.line`, stuck 5 degrees off level, sized by `TextSize.fit` inside the flat field every stage leaves whole (`TitlePage.sticker_field`, `sticker_torn`). The words do not wear; the sheet does.
- It is not a control: no focus, hover or press. A test holds its round over the whole sun disc and clear of the name, banner, cloth, boards, the file card and every face, at every text size and window, and the playtest walk fails if the demo's title lacks it or the full game's has it.

**The family's file.** [ADR 0022](0022-the-file-and-unofficial-builds.md) puts the file's mark on the title. It is a part (`FileStamp`, `RoomParts.FILE_CARD`): a painted manila card with a red wheat-ear seal, painted again for stage 6 with stains and a blighted ear. The file's name and count are typed on it in the ledger typewriter face on a calm ground the cut keeps. The card stands on the post's top with its foot behind the first board. Its words grow with the text size only while the card's top stays under the sun (`TitlePage.sun_foot`).

**Notices.** A notice on the title (ADR 0037) is nailed to the signpost in the boards' place (`SessionNotice.hung`, `TitleScreen._hang_notice`) instead of the common centred sheet, which would cut the name in half. Its choices are boards, the page's own boards and the file card are hidden until the last notice is read, and the name stays whole under a dim lighter than other notices'. Notices of other pages keep the common sheet.

**Leaving.** Every way on but Quit is left down the road with `RoomLeaving`, with the same exceptions for reduced motion and "No flashes". **Arriving** takes about a second and a half: the poster is laid down, the name is pressed letter by letter, and the cloth and boards fade in from the top down.

## Consequences

- The eyebrow over the name is not on the page; the banner holds the name alone.
- The title painting is loaded only while the title shows, so the table's texture memory is unchanged.
- `tools/cut_store_parts.py` takes its data file, so one tool cuts both pages. It can end paint clear of an object's edge (`clear`), cut a painted state by an outline, and shift an edit that came back a few pixels off its crop (`shift`).
- Rejected: Continue on the cloth with New Run on a board while a run is saved (it would change which control holds the focus when the title opens); a taller post (it would cross the sun and later the eye); boards that shrink as their number grows (a board any lower cannot hold its words at the largest text size).
- Typed text on the cloth and a shader that wore the board's type were rejected: the first looked like a label on top of the picture, the second cost legibility.
