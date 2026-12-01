# ADR 0045: The title is its poster

- Status: Proposed, 2026-11-29. The owner asked for the title after the store ([ADR 0044](0044-the-store-is-a-room.md)) and judges it by its frames; the detail below is the agent's.
- Scope: the title screen. It keeps ADR 0044's five rules and changes four of its particulars, each for a reason the store did not have.

## Why this needs a decision

ADR 0044 was written for a room: a wall that stretches, paper to print on, parts cut from sheets and a door to leave by. The title is a poster of a crowd under a sky. It has no wall, its largest thing is red cloth, two of its things are held by painted hands, and nobody leaves a field by a door.

## Decision

**The thing and its control.** The game's name, with the line under it, is lettered on the red banner the crowd carries. New Run is the cream cloth two of them hold up. Every other choice is an arrow board nailed down a signpost at the roadside, pointing to the village: Continue while a run is saved, the collection, the history, the arrival again once it has been played, the settings, the credits and Quit. A fresh profile's post has five boards and a full one seven; the bare post shows under the last.

The four changes:

1. **One painting, cropped, not stretched.** A sky of rays cannot stretch as a plain wall can. The poster covers the screen about its middle, so a taller screen crops its sides (`TitlePoster`). Where the banner, the cloth and the post lie is data beside the painting (`TitlePage`), the same at every corruption stage, and a test reads the three paintings to hold them to it.
2. **Lettering on cloth is the cloth's own.** ADR 0044's rule 2 asks for dark ink on calm paper. The cream cloth has it. The banner is red, so its lettering is what a banner's is: the name in gold inside a wide line of ink, the line under it in paper letters edged in ink. Either the ink or the gold stands off the red at 3 to 1 or more at every stage, which a test measures on the paintings. The name is display type and holds its size (ADR 0034), and so do the cloth's words, New Run, which are set at 64 px: a base of 40 px or more does not grow, since at Standard it is already larger than body text is at Largest. The line under the name grows with the text size while the two stand clear inside the cloth, never under Standard, and stands under the name by six tenths of its own size or more, so two lines of heavy type edged in ink never read as touching. A reader of the frames of 2026-11-30 put the line 5 to 8 px from the name's first letter at Largest. Measured on those frames, the nearest the line's fill comes to the name's is 36 px at Standard, Large and Largest alike (32 px at the last stage), which leaves about 25 px between their inks. The gap is the same at every size because the two hang on one curve; the line only grows wider than the name and so stands out past its first letter. It stays as it is.
3. **Words hang as their cloth does.** The banner sags and the cream cloth leans. Straight type on either reads as pasted on, which is the fault the owner caught on the store's sign. Each letter on the banner stands on the cloth's line and leans with it (`Sag`), and the cloth's words lean as the cloth does. The banner's lettering stands a little over the middle of its cloth, since the name is mostly small letters and a line of type wants more room under its feet; a board's words stand a little over its middle for the same reason. Across it they stand on the middle of its body, between its blunt end and where its point begins, and the boards of one post share one column: every board is as long as the longest words need to stand on that middle. Only where the boards already reach the screen's margin (the taller window at the largest text) is the column a little right of the middle, and it is one column still.
4. **A thing held by painted hands stays in the painting, and its other state is painted too.** A cloth cut out as a part would have to meet its holders' wrists to the pixel at every stage. At rest the cream cloth is the painting itself and nothing is drawn (`ClothButton`). Its lit state is a picture of its own, as the store's bell and curtain have theirs: the same crop of each of the three paintings, painted again with the sun shining through the cloth, and cut by the cloth's outline a little inside its ink (`tools/cut_store_parts.py`, `paintings` in `tools/title_parts.json`), so the painting's own outline, fists and folds stay and only the cloth's face changes. The boards are parts cut from one sheet, as the store's are, since their number changes.

**Answers.** One thing on the page is lit at a time. The pointer takes the focus with it, so the thing the hand is on is the thing a key would press, and the cloth is unlit while the hand is on a board. No line or box is drawn round anything.

A lit board has a soft glow behind it in its own shape (`RoomGlow`, as [ADR 0044](0044-the-store-is-a-room.md) has it since the owner asked for a glow in place of an edge on 2026-11-29), catches the light and stays turned on its nails toward the hand, its point lifted; held down it is pushed back level and darkens. The glow's light is the sun's, paler than the store's gold (`TitlePage.glow_color`), and reaches less far, since another board is close by.

The lit cloth shows its lit picture: the sun shines through it, a pale disc behind the words with broad rays to the cloth's edges, gold beside cream. The first build answered with what could be computed over the painting, a lighter tint, a swell and a glow; on a pale cloth in a bright poster a fresh reader could not find it in a second, and the swell smeared the cloth's top edge into a band. The owner chose a painted state on 2026-11-30 ("Paint the lit cloth"), and the tint, the swell and the glow are gone. The rays are told by lightness as well as colour, so the grayscale walk finds them, and a test measures it on each picture: the lit cloth's lightness stands off the cloth's at rest, and its lighter rays off its darker. The picture changes at once under reduced motion and comes in over the room's `open_time` otherwise. Held down, the picture darkens, as a pressed board does. It worsens with the painting: at stage 4 a faint ring stands round the disc and three rays end in fingers, and from stage 7 what shows through the cloth is an eye, its rays arms. Under the words every one of the three keeps ink readable, which a test measures on the worst patch. Nothing idles.

**Leaving.** Every way on but Quit is left down the road: the page is pushed toward where the road runs out of sight and the light fills the screen, by `RoomLeaving` as the store has it, with the same exceptions for reduced motion and "No flashes". Nothing on the page is lit while it is left.

**Arriving.** As before, in about a second and a half: the poster is laid down, the name is pressed letter by letter, and the line, the cloth and the boards from the top down only fade.

## Options not taken

- **Continue on the cloth, and New Run on a board, while a run is saved.** It may be the better order for a returning player. It would change which control holds the focus when the title opens, which the title's tests and the notices pin, so it is left for the owner to weigh.
- **A taller post, up to the sun.** The post would cross the sun, and later the eye.
- **Boards that shrink as their number grows.** At the largest text size a board any lower than it is cannot hold its words.

## Consequences

- The eyebrow over the name ("A Fight the Landlord roguelike") is not on the page: the banner holds the name and one line, and the line under the name says the same thing. The string stays in the table.
- The title has its own painting at stages 0, 4 and 7 (`art/backdrops/title_poster.png`). The art library names it by its file, so it is loaded only while the title shows and the table's texture memory is as it was. The pages that open and close a run keep the older poster behind their sheets until they are rebuilt.
- `tools/cut_store_parts.py` takes its data file, so one tool cuts both pages.
- The family's file stamp (ADR 0022) leaves the top right corner, where the sun is and later the eye. It stands at the right edge under the sun, over the rays and above the first board (`FileStamp.stand`).
- `tools/cut_store_parts.py` also cuts a painted state of a thing that is part of a painting, by its outline, and moves an edit that came back a few pixels off its crop (`shift`). The title's three lit cloths and two cards are in the title's two atlases.
