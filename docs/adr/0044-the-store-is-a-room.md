# ADR 0044: The store is a room

- Status: Accepted, 2026-11-28, by the owner's choice of "store first" after seeing a concept picture. The detail below is the agent's; the owner judges by playtest.
- Scope: the state store and the black market, and what any page built this way after them must keep to.

## Why this needs a decision

The owner pointed at a video in which a game's menu went from good text laid over its level to signs made of the level's own stone and vines, torches that light on hover, and a Start that walks into the level. Their point was that the interface should feel like part of the game. Our store paints a good room and then hides it behind panels and rows of like rectangles.

`art/STYLE.md` and `design/UI_LANGUAGE.md` say the opposite: the interface stays plain ink and paper, so that the art carries the dread. Building the store as a room reverses that rule for this page, so it needs its own.

## Options

1. **Keep paper panels and paint better ones.** Rejected: the owner's complaint is the panel, not its print.
2. **Paint the whole page as one picture with its words in it.** Rejected: words would not scale with the text size, change with prices or reach keyboard and gamepad.
3. **One empty room as the backdrop, and every control a painted thing cut out on its own, standing in it, with the engine's words on it.** Chosen.

## Decision

Five rules, for this page and any page after it.

1. **Every control is a thing that could be in the room, and it stands on, hangs from or is pinned to something.** Nothing floats.
2. **The words are the engine's.** Art carries no lettering. Every text keeps its size under [ADR 0034](0034-text-size.md) at every text size, in dark ink on calm paper. A part that words are printed on keeps a calm ground where they go, however worn it is.
3. **A thing answers the hand as that thing would.** A frame tips toward you, a clipboard swings on its nail, a bell goes down, a curtain draws, a lid opens, a seal lifts, a door opens. Never a generic glow, and never a colour swap alone.
4. **Things share one light (warm, top centre), one ink line and one wear,** because they were painted from one concept.
5. **Going somewhere is seen.** You leave by the door.

**The thing and its control.** The state store is a hanging sign, a coupon booklet on a nail, a rail that the Reforms in force are clipped to, three framed prints and two clipboards, a back shelf with a cubbyhole for each control (a bell rerolls, a curtain leads to the black market, a card box holds the deck, an ink pad is the marking desk, the cards for the deck stand in a rack), the cork board your things are pinned to, a wire stand, two easels, and the door, which is Next Quota. The black market is the same room at night: its warning is the first slip on the rail, its plot stall a clipboard, its upgrades labelled cubbies, and its way back the closed door.

**One painting, two heights.** The backdrop is one painting with its printed border cropped off, drawn as wide as the screen. Its mural hangs from the top and its counter stands on the bottom; the plain wall between them is all that stretches, so a taller screen has more wall and never more counter. Where the counter's edge and the doorway lie is data beside the painting (`StoreRoom`), and what stands on them reads it.

**Parts.** Every part is cut from the painted sheets by `tools/cut_store_parts.py`, twice: as it is at corruption stage 0 and decayed, from stage 6. Both versions are trimmed to one box, so one set of margins serves both. The palette step that icons go through is not run on them: at 27 colours the brass and gilt turn brown. The words' grounds on the tag, the labels and the booklet are quieted as they are cut.

**Focus is as visible as hover and is not told by colour alone.** What has the focus shows its open state and a soft gold glow behind it in its own shape (`RoomGlow`), the gold a ready choice already has, on hover and on focus alike. The glow is lighter than the wall and the shelf by at least 3 to 1, so it reads in grayscale; no line or box is drawn round anything. (An earlier version traced a gold edge from a ring picture cut for each part; the owner asked for a glow on 2026-11-29 because not all our buttons fit a rectangular shape, and the ring pictures are gone.)

**Leaving.** The page pushes toward the doorway and the light fills the screen; through the curtain it goes dark. It takes about 0.45 s. The command is sent on the press, a second press changes nothing, and any press while it plays ends it. Under reduced motion or "No flashes" the page cuts straight across, so neither ever sees a screen full of light.

**Nothing idles.** Nothing sways, pulses or flickers on its own (`art/STYLE.md`, Motion).

**When it does not fit.** The margins give way first, to 30 px at the sides. Then the Directives' documents and the Cadres' rules fit down, never under Standard, as ADR 0034's rule 5 has it. No text is set smaller to make room for art.

## Consequences

- `art/STYLE.md` and `design/UI_LANGUAGE.md` say the interface is plain ink and paper except on a page built as a room.
- The old store backdrops are replaced. Nothing else used them.
- Other pages keep their panels until the owner has judged this one. `RoomBox`, `RoomParts`, `PropButton` and `RoomLeaving` are written to be used by them.
- The black market gets a painting of its own later; until then it is the store's room under its night tint.
- The title is the next page built this way ([ADR 0045](0045-the-title-is-its-poster.md)), with four particulars of its own.

## Amendment, 2026-12-11: the menu over the room

The owner opened the menu with Escape in the store and found it "a bit weird". The app's menu, the one over every page away from the table, was 0 px square: its anchors were set with no offsets, so its sheet stood in the window's top left corner with no dim behind it and nothing under it held off. The menu is now one behaviour on every page that opens it, the room included.

- **On a layer of its own.** The menu stands on its own canvas layer (`PauseMenu.LAYER`, over the keyword slips' layer and under the screens' wipe and the film pass), so its sheet is centred in the window and its dim covers the whole viewport whatever the page under it has scrolled, panned or lifted, and over anything the page draws on a layer of its own. A theme does not pass down through a canvas layer, so the layer (`ThemedLayer`) gives the menu the app's theme and gives it again when the text size changes. The books' notice stands one layer over it, the same way.
- **One dim.** A neutral dark grey at 0.8 (`PauseMenu.DIM`), at the table and away from it alike, in place of the warm near-black the table's had.
- **Nothing under it answers.** No click, hover or key reaches the page; a drag is cancelled, a word's slip is put away, and the hover of what the pointer rests on goes as it opens. Escape or Resume shuts it and gives the focus back to what had it.
- **One sheet.** The table's menu is the same sheet with Deck added, since the deck sheet is the table's, and its settings say when a new text size reaches the table. Escape on the black market still goes back to the store, as its Back does, and on the dossier and the last round's summary, which the menu opens, it goes back too; the title has no menu.
