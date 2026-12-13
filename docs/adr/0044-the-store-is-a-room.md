# ADR 0044: The store is a room

- Status: Accepted (2026-11-28)

## Context

The store painted a good room and then hid it behind panels and rows of like rectangles, so the interface felt separate from the game. `art/STYLE.md` and `docs/UI_LANGUAGE.md` say the interface stays plain ink and paper so that the art carries the dread. Building the store as a room reverses that rule for this page, so it needs its own rules.

Options considered:

- Keep paper panels and paint better ones: rejected, because the panel is the problem, not its print.
- Paint the whole page as one picture with its words in it: rejected, because words would not scale with text size, change with prices or reach keyboard and gamepad.
- One empty room as the backdrop, with every control a painted object cut out on its own and standing in it, with the engine's words on it: chosen.

## Decision

Five rules apply to the state store, the black market and any page built this way later.

1. **Every control is an object that could be in the room, and it stands on, hangs from or is pinned to something.** Nothing floats.
2. **The words are the engine's.** Art carries no lettering. Text keeps its size at every text size ([ADR 0034](0034-text-size.md)), in dark ink on a calm ground. A part that words are printed on keeps a calm ground where they go.
3. **An object answers the hand as that object would.** A frame tips, a clipboard swings on its nail, a bell goes down, a curtain draws, a door opens. Never a generic glow, and never a colour change alone.
4. **Objects share one light (warm, top centre), one ink line and one wear.**
5. **Going somewhere is seen.** You leave by the door.

**The state store** is a hanging sign, a coupon booklet, a rail that the Reforms in force are clipped to, framed prints and clipboards, a back shelf with a cubbyhole for each control (a bell rerolls, a curtain leads to the black market, a card box holds the deck, an ink pad is the marking desk, a rack holds the deck's cards), a cork board for the player's items, and the door, which is Next Quota. The black market is the same room at night: its warning is the first slip on the rail, its plot stall a clipboard, its upgrades labelled cubbies, and its way back the closed door.

**Layout.** The backdrop is one painting with its printed border cropped, drawn as wide as the screen. Its mural hangs from the top and its counter stands on the bottom, and only the plain wall between them stretches, so a taller screen has more wall and never more counter. Where the counter's edge and the doorway lie is data (`StoreRoom`, `data/ui/store_room.gd`). When space is short the side margins give way first, to 30 px, then the Directives' documents and the Cadres' rules shrink, never under Standard text size. No text is set smaller to make room for art.

**Parts.** `tools/cut_store_parts.py` cuts every part from the painted sheets in two versions, corruption stage 0 and decayed from stage 6, trimmed to one box so one set of margins serves both. The icon palette step is not run on them, because it turns the brass and gilt brown.

**Focus** is as visible as hover and is not told by colour alone. What has the focus shows its open state and a soft gold glow in its own shape (`RoomGlow`), on hover and on focus alike. The glow is at least 3 to 1 lighter than the wall and shelf, so it reads in grayscale. No line or box is drawn round anything.

**Leaving.** The page pushes toward the doorway and the light fills the screen (through the curtain, it goes dark). It takes about 0.45 s. The command is sent on the press, a second press changes nothing, and any press while it plays ends it. Under reduced motion or "No flashes" the page cuts straight across.

**Nothing idles.** Nothing sways, pulses or flickers on its own (`art/STYLE.md`, Motion).

**The menu over the room.** The app's menu (`PauseMenu`) is one behaviour on every page that opens it:
- It stands on its own canvas layer (`PauseMenu.LAYER`, over the keyword slips and under the screens' wipe and film pass), so its sheet is centred and its dim covers the whole viewport whatever the page below has scrolled or panned. A theme does not pass down through a canvas layer, so `ThemedLayer` gives the menu the app's theme and refreshes it when the text size changes.
- One neutral dark dim (`PauseMenu.DIM`) at the table and away from it.
- Nothing under it answers: no click, hover or key reaches the page, a drag is cancelled and word slips are put away. Escape or Resume shuts it and returns focus to what had it.
- The table's menu adds Deck. Escape on the black market goes back to the store, as its Back does, and on the dossier and the last round's summary it goes back too. The title has no menu.

## Consequences

- `art/STYLE.md` and `docs/UI_LANGUAGE.md` say the interface is plain ink and paper except on a page built as a room.
- Other pages keep their panels. `RoomBox`, `RoomParts`, `PropButton` and `RoomLeaving` are written for reuse.
- The black market uses the store's room under a night tint until it gets a painting of its own.
- The title is built the same way ([ADR 0045](0045-the-title-is-its-poster.md)), as is the table ([ADR 0046](0046-the-table-is-a-desk-under-glass.md)).
