# Commons style bible

The rules every image in `art/` follows. The direction is [ADR 0015](../docs/adr/0015-art-direction.md): Mao-era propaganda posters, distorted by cosmic horror until no real nation can be named. The look changes over a profile through ten hidden corruption stages ([ADR 0018](../docs/adr/0018-escalating-corruption.md)), so most key assets exist in several stage versions. The interface itself stays plain ink and paper ([UI language](../docs/UI_LANGUAGE.md)), except on pages built as a painted room.

## Pages built as a room

On these pages every control is an object in the picture, and the page follows the five rules of [ADR 0044](../docs/adr/0044-the-store-is-a-room.md). Every other page stays ink and paper.

- **State store and black market** are painted rooms ([ADR 0044](../docs/adr/0044-the-store-is-a-room.md)).
- **The title** is built as its poster ([ADR 0045](../docs/adr/0045-the-title-is-its-poster.md)). Its name is lettered on the banner the crowd carries, New Run on the cloth they hold up, and the other buttons on arrow boards down a signpost.
- **The table** is the brigade office's desk seen from above ([ADR 0046](../docs/adr/0046-the-table-is-a-desk-under-glass.md)). The poster lies under the desk's glass with the notices, the roster and the line that says what the player is, flat and without shadows. The cards, the villagers' cards, the ledger and the controls lie on the glass with contact shadows. Whose turn it is shows as a gold glow behind the villager's card in its shape, never a frame or border.
- **The first-launch pages** lie on the same desk ([ADR 0051](../docs/adr/0051-the-arrival-begins-at-the-register.md)). The household register lies open on the glass with the village's families on its left page and the line for the player's name on its right, a tray of name seals under it, a cup of lot sticks beside it, and the content note folded under the paperweight on the wood. Rules, seal marks and the wash on the lit line are drawn by code and wear with the art; red is kept for the right page's head and the seals' marks, gold for the glow.
- **Motion on these pages.** Each object moves as itself when used (the stamp strikes, the mug is lifted and set down, the tile turns over). Loose objects answer a touch with a small motion that ends where it began. Nothing moves on its own.

## Palette

[`palette.json`](palette.json) lists 27 colors as hex values. Eight have named UI roles, and nineteen are poster print inks sampled from the existing art. The cleanup script (`tools/art_cleanup.py`) quantizes every finished image to this palette, so assets from different generations still read as one print run. A color with a UI role keeps that one meaning everywhere:

| Name | Hex | Meaning |
| --- | --- | --- |
| ink | `#1e1a16` | Text, outlines, line work |
| paper | `#efe3c8` | UI paper ground |
| paper_light | `#f6edd9` | Pinned cards and notices |
| stamp_red | `#b02a17` | Zeal, the landlord, stamps |
| gold | `#e0b84a` | Landlord trim, gilt |
| coupon_green | `#3f6338` | Ration coupons, and nothing else |
| hill_blue | `#6f8a9a` | Distant hills and shade, early stages only |
| field_green | `#8a9a4a` | Fields and leaves, early stages only |

Blue and green leave the art as corruption rises. By stage 6 the art is printed in red, ochre, cream and ink alone.

## Print

- **Line.** One ink weight per asset: about 3 px at 1080p for the main contours, and about half that for hatching. No soft airbrush outlines.
- **Fill.** Flat silkscreen blocks with two or three tones per color. Gradients appear only in sun rays and halos.
- **Texture.** Aged poster paper: fold lines, foxing, tea rings and torn edges. Print misregistration of 1 to 3 px on large red blocks. The paper ages with each stage, but the play area always stays calm and low in contrast, so the cards read clearly.
- **Grime never costs readability.** A name or a rule the player must read is drawn in dark ink over the stains, at 16 px or more on a 1080-high screen, at every corruption stage. Wear the paper, not the words.

- **Nothing is clean.** Even at stage 0 there is a little grime on everything, and it worsens with every stage. This holds for things drawn in code as much as for painted art: no pure white, no fresh colour, no perfect edge. The dice bowl is the model (`BowlGrime`): its glaze is yellowed, crazed and tea-stained from the start, each stage adds cracks, chips and dirt, and at the deep stages the red 1 on the die is an eye.
- **Light.** One warm source, top center, where the sun or eye sits in each poster. On the table, the lamp sits in the same place.
- **Composition.** Heroic upward poses, crowds in rows, banners on the diagonal, the sun at the top. Key detail goes at the edges, never under where cards lie.

## Fixed prompt prefix

Every generation prompt starts with this prefix, then describes the subject and gives its corruption stage from the table below:

> Aged 1960s village silkscreen propaganda poster, flat ink-outlined print with slight misregistration, red, gold and cream inks on worn paper, no text, no lettering, no flags with emblems, no stars, no real people.

Edits of an existing asset attach it as the edit target and say what must stay unchanged. Every result is logged in `art/sources/manifest.csv`.

## The ten corruption stages

The player never sees which stage they are in. Each stage keeps the one before it and adds a little more. An asset doesn't need every stage: a missing stage uses the nearest earlier one (`ArtStages`). Most assets carry stages 0, 2, 4, 6 and 9.

| Stage | What the art shows | Example in the game |
| --- | --- | --- |
| 0 | Sincere, cheerful propaganda with nothing wrong in it. A plain red sun, normal eyes, wheat and tools, blue hills, clean paper | `art/backdrops/stages/table_surface_s0.png` |
| 1 | One wrong detail, easy to miss: one face in a crowd not quite smiling, or a shadow pointing the wrong way | |
| 2 | Smiles a little too wide and too alike. The sun's rays are slightly uneven | |
| 3 | A faint ring inside the sun. One raised hand too many in the crowd | |
| 4 | The ring reads as an iris. A few rays taper into thin fingers. All the smiles are identical | `art/backdrops/stages/table_surface_s4.png` |
| 5 | Pale outlines of hands in the rays. Eyes in the background clouds. Blue and green are nearly gone | |
| 6 | The sun is an eye with eyelids. Faces turn blank or show only their whites. The paper is torn and stained | |
| 7 | The eye stares outward. Its rays are reaching arms, and the crowd raise their arms toward it | `art/backdrops/table_surface.png` |
| 8 | Shapes too large to see whole in the clouds, and limbs among the banners. The crowd shares one face | |
| 9 | Full cosmic horror. The eye fills the sky, and hands come out of everything. Still printed as a poster, still with no gore | `art/cards/card_back.png` |

**Horror rules.** Absence over spectacle: no blood, wounds or bodies, ever. The horror is in the eye, the hands, and smiles held too long. Each stage stays readable as the same poster, so the player notices the change rather than watching it happen.

## Motion

Everything on screen is paper, cloth and ink in a brigade office, and it moves like those things. Three materials carry all motion, so every screen feels like one game.

| Material | How it moves | Used for |
| --- | --- | --- |
| Paper | Has weight. It is thrown, turns in the air, lands with a knock and hops when counted | Cards, chits, coupons, sheets |
| Red cloth | Whips across the whole screen and off again, like a banner pulled taut | Calls, bombs, round ends: the `Callout` |
| Ink | Is pressed down from large to its place, and stays | Stamps, seals, verdicts, totals landing |

Rules:

- **Size follows weight.** A beat is either local or total. A pass is tagged on the seat that passed. A call, a bomb and a round's end take the whole screen for under a second and a half. Nothing floats at medium size over the table.
- **The poster's sun rays are the speed lines.** They turn behind a takeover and nowhere else.
- **Every score is counted where the player can watch.** Grain counts up as the cards hop, Rate and Zeal are stamped on, the total rolls and flies to the ledger.
- **A choice that is ready looks ready.** A playable selection rises and its edge turns gold; the Play stamp swells.
- **Motion never carries a fact alone.** The ledger, seats and meters show the same thing at rest, and reduced motion keeps every fact.
- **Decay comes later.** As corruption rises the same moves should smear, stutter and thin out. Build the clean version first.
- **The slow horrors are wrong details, not events.** Four are drawn in code, with no image files, and nothing of them shows on a clean profile:
  - an eye printed faint on the card backs that later turns, slowly, toward the pointer;
  - a card or two in the hand whose print shivers by a fraction of a pixel, more of them and further as the run worsens;
  - names on the brigade's typed roster fading one by one to a scraped patch of paper;
  - villagers' talk turning into slogans, then two of them saying the same one.

  Each starts as one thing a player may not be sure they saw: never a jump, never a flash. Reduced motion stills the eye and the hand. The print is grimed by the stage like every drawn thing (`BowlGrime`).
- **A page arrives in order, and can be read as it does.** Its pieces come in from the top down, each over about half a second and a tenth apart, and a long page is whole inside about a second. Nothing waits on it: every button works from the first frame.
- **One moment a page.** A page has at most one piece that arrives its own way, and the rest only fade and settle. On the title that piece is the name, pressed letter by letter like poster type. Small print (an eyebrow, a row of minor buttons) only fades.
- **What does not move.** Backdrops hold still once a page is in, and so does dressing. Nothing pulses, floats or shimmers to fill a quiet page; the one thing that moves is the thing to look at.
- **How often sets how long.** A motion seen many times a minute is nearly instant, and one seen once a Set may take the screen for a second. A moment seen every round (an envelope opening, a tally) can be ended by a click.
- **Other seats wind up; the player does not.** A villager's seat swells for a beat before its cards leave, so a play the player did not choose can be followed. The player's own play answers at once, with its weight in the landing.
- **A routine thing and a scarce one never look alike.** What comes seldom carries a mark a routine thing never has, pressed in ink as the page settles, and the mark is there at rest. Only the top of the ladder gets one: mark everything and the mark says nothing.
- **A hover is small and quick.** A lift of a few percent over about a sixth of a second, and a press sinks under it.

## Marks on cards

Marks ([ADR 0021](../docs/adr/0021-starter-content-set.md), [ADR 0041](../docs/adr/0041-marks-on-deck-cards.md)) are drawn in code at 30 by 32 card pixels on the card's left edge, each a shape of its own so they part in grayscale:

- **Stamp:** a tilted vermilion name-seal chop with gaps where the ink missed.
- **Model:** a red and gold rosette with two ribbon tails, tarnished round its boss.
- **Sheaf:** an upright ear of wheat in the Grain's ochre with a red band at its foot, rubbed with wear.
- **Pennant:** a long vermilion pennant on a dark staff, in the Zeal's ink, its fly cut deeper as it frays.
- **Surplus:** a ration-green coupon wider than tall, leaning the other way from the chop, both short ends torn along the perforation and foxed with tea spots that spread with the stage.

## Motion in use

Motion is built for callouts, the score tally, thrown cards, seat tags, the Quota bar and its seal (`InkSeal`), meters that swell as they move, the kitty turned face up, a purchase sealed "approved" and pinned to the board, the audit as two dice thrown into a porcelain bowl (one tinted for each villager; a red 1 means an audit), a gold "overfulfilled" seal on the Quota report, the title's arrival (the poster laid down, the name pressed, the rest in order), the wind-up before a villager's play, and the Scarce stamp pressed on a Cadre that seldom reaches a counter.

In the store's room a leaf tears off the booklet and drops for each purchase, frames tip, clipboards and tags swing once, and the page is left by the door. On the title's poster the name hangs as its banner sags, the cloth swells toward the hand where no fist holds it, a board turns on its nails toward the hand and holds, and the page is left down the road.

## Files, sizes and atlases

- **Names** follow `category_name_variant`: `cadre_stakhanovite`, `portrait_wang_face`, `icon_famine`. A corruption-stage version adds `_sN`, as in `table_surface_s4`, and lives in a `stages/` folder next to its base asset.
- **Import sizes.** Backdrops import at full size. Portraits, card stock and paper textures are capped at 512 px on their long side (`process/size_limit`), because nothing on screen draws them larger; Cadre art is capped at 384 px. A full table scene must stay under 128 MB of texture memory (`tools/texture_budget.gd`, run in CI).
- **Atlases.** Small UI sprites are packed by `tools/pack_atlas.py` into `art/atlases/atlas_<category>.png`, at most 4096 x 4096, with one `AtlasTexture` per sprite in `data/ui/atlas/`. The game loads the AtlasTexture, never the loose sprite. Mipmaps stay off for UI.

## Reference images

Use these assets in the repository as `--ref` attachments when generating:

- Style: `art/backdrops/title.png`.
- Portrait framing: `art/portraits/portrait_wang_face.png`. The whole head sits inside the frame, centered, in 4:5.
- Stage 0, the innocent end: `art/backdrops/stages/table_surface_s0.png`.
- Stage 9, the horror end: `art/cards/card_back.png`.

## Do and don't

| Do | Don't |
| --- | --- |
| Use upturned faces, banners, wheat, rays and crowds | Use real flags, the star, the hammer and sickle, or any national emblem |
| Use invented, unreadable stamp shapes | Use Chinese characters or any lettering in the art |
| Keep the corruption in the eye, the hands and the smiles | Use gore, bodies, or suffering played for shock |
| Keep the play area calm and low in contrast | Put detail where cards lie |
| Wear, stain and yellow anything drawn in code | Draw a clean, new-looking object at any stage |
| Keep each villager's whole head inside the frame, centered in 4:5 | Crop a face at the frame edge |
| Treat red as the poster's ink | Use red to mean anything but Zeal or the landlord in the UI |
| Make stage variants by editing the existing asset | Regenerate a stage from scratch, which breaks the continuity between stages |
