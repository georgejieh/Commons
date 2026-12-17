# ADR 0051: The arrival begins at the register

- Status: Accepted (2026-12-16)

## Context

A first launch shows three pages before the table: the content note, the page where the family's name is chosen, and the Arrival page with Wang's line, Sit in and Skip. They were plain paper sheets over the old poster backdrop with ordinary buttons, so the game's first minute looked like a different game from the desk the player then sits at ([ADR 0046](0046-the-table-is-a-desk-under-glass.md)). The name page is also opened from Settings to rename the family.

Options considered:

- Keep the paper sheets and restyle them: rejected, because the sheets are interface laid over a picture, the problem ADR 0046 solved for the table.
- A wall roster by the office door with name tags on hooks: rejected, because it needs a second room, and the cut from the wall to the desk would come between registering and playing.
- The household register open on the same desk: chosen. Writing the family into the village's register is arriving, done with the hands, and the pages happen where the game is played, so the table opens without a cut.

## Decision

**One desk.** The three pages share one desk (`ArrivalDesk`), built from the table's own pieces: the backdrop, the poster under the glass and the glass (`DeskBackdrop`, `DeskPoster`, `DeskGlass`), at the art stage in force and in the lamp's calm light with nobody watching (`TableAtmosphere`). It uses the table's grid (`TableDesk.centre_x`, `DeskTop.glass`). Moving between the three pages replaces the screen with no wipe and no sound (`App.show_in_place`); leaving them for the title or the table keeps the wipe.

**Objects and controls.**

| Thing | Where | What it does |
| --- | --- | --- |
| Household register, open (`RegisterBook`) | On the glass, its gutter on the centre line | Left page: the village's families, each on a ruled line with a red seal mark at its end. Right page: "Your family's name" in red and the line the name is written on |
| Seal tray with 24 name seals (`SealTray`, `NameSeal`) | On the glass under the register, centred | The offered names; pressing a seal writes its name |
| Lot cup | On the glass left of the register | Random; a stick stays drawn until the name changes another way |
| Stamp on its pad | On the wood where Play's stamp stands at the table | Confirm |
| Folded notice under the paperweight | On the wood where the ledger lies at the table | Opens the content note again |
| Open notice (`NoticeSheet`) | Over the darkened desk, where the Rules spread lies | The content note, with a Continue plate |
| Pencil | In the register's gutter | A loose object that answers a click |
| Wang's slip (`TutorialSlip`) | In the tray's place, centred | The Arrival page's line and Sit in |

Labels lie under their things as on the table; the seals carry their names. Skip is a plate on the rack's line, standing where it stands at the table during the arrival: its paint ends `DeskTop.rack_gap` before the paint of Menu's keys whatever the rack holds (`RackLine.arrival_skip`), and the rack's row ends one of its own gaps before it. So Skip does not move when the table opens.

**The pages.** The content note is the notice lying open over the desk, which takes no click or focus; Continue folds it back under its paperweight and the register opens in place. On the register the line is focused and editing on open; while it is the lit thing a warm wash lies on the paper under it and its rule is heavier, so focus does not rely on colour. Hover or focus lifts a seal with the gold glow behind it in its own shape, and the seal whose name is on the line stands raised with a longer shadow, never past its compartment's upper rail. On Confirm the stamp is carried off its pad to an accepted name's line (`StampCarry`), drawn larger and over a fainter shadow the higher it is: the seal shows at the line's end as the stamp lifts, and the page moves on once the stamp is back on its pad. A refused name gets no mark, only a rap of the stamp on its pad: the reason is written on the lines under it, and a village family holding the name has its entry underlined heavier and crossed before its seal mark. On the Arrival page the register shows the family's name with its seal, the tray is gone with Wang's slip lying from where its top was, and the cup, stamp and folded notice lie still with no labels. One thing is lit at a time: the control under the pointer, or with nothing under it, the one with the focus.

**Layout and type.** Where things lie is data (`RegisterLayout`, `data/ui/register_layout.tres`), with the tray's compartment floors measured from the cut art. The register is drawn at its own size with its gutter on the centre line; the tray stands `tray_gap` under its paint and above the glass's lower edge. Rules and seal marks are inked by code (`LedgerRules.ink`, `OfficeStamp.band`), so words sit on their rules at every text size, and they wear with corruption. Each page's head keeps its distance over the first words under it as the text grows. Family entries and seal names use 24 px through `TextSize.px`; a seal's name is fitted down to its paper face at larger sizes, never under Standard. The name on the line is 40 px display type. A label wider than its thing on the wood is moved right so it stays clear of the glass.

**Motion.** The stamp, the cup, the seals, the notice growing out of and back into its slip (`BookletRise`), the paperweight and the pencil move as themselves. Only the stamp's carry delays the page, and under reduced motion every control shows its end state at once.

## Consequences

- `SurnameTicket` is gone; `SurnameScreen.seals()` returns the name seals. `tutorial.arrival.title` is no longer used and is removed.
- `PropButton.kept_open` holds a prop's open picture, for the cup's drawn stick, and `PropButton.thing_away` leaves a prop's picture out while the stamp is carried.
- The parts are cut by `tools/cut_store_parts.py` from `tools/arrival_parts.json` and packed into `art/atlases/atlas_arrival.png` and its stage 0 twin.
- Tests: `tests/integration/test_register_desk.gd` holds the desk at every text size in both windows in its fullest state; `test_register_page.gd`, `test_surname_ui.gd`, `test_arrival_page.gd` and `test_skip_confirm_layout.gd` hold the pages' behaviour. The tutorial walk frames the note, the register at rest and at two corruption stages, a hovered seal, a refusal, the longest name, the drawn cup, the stamp carried, landing and lifting, the note reopened, the Arrival page and Skip's question.
