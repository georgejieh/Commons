# UI language

Commons' visual language is the propaganda-poster direction of [ADR 0015](adr/0015-art-direction.md). The rules for the images themselves are in [art/STYLE.md](../art/STYLE.md).

This file records the games Commons looked at, the problem each one solves, and Commons' own answer. Nothing is traced or copied from them: no layout, color scheme, typography or asset.

## What each reference solves

| Reference | Problem it solves | How it solves it | What Commons takes |
| --- | --- | --- | --- |
| Balatro | Reading a score as it builds | A fixed left column holds the target, the round score and the hand's two factors as two big colored numbers (Chips in blue, Mult in red). The scoring cards and then other effects resolve one at a time while the factors change | Show the score in visible stages, one modifier at a time, and give each factor one color that never changes |
| Luck be a Landlord | Making escalating pressure feel physical | The rent due and the spins left stay visible in normal play, over a bold, flat background | Keep the Quota and the rounds left in view during play |
| Inscryption (Act I cabin) | An opponent in the room and a table you sit at | A first-person view across a table, with the opponent above the board, mostly in shadow, and props that are part of the room | Put the villagers across the table from you, as people, not as panels |
| Slice & Dice | A whole fight on one screen | Heroes in a column on the left and enemies on the right, each unit's status in one compact row | Fit a whole trick on one screen: every seat's last play stays visible until the trick ends |
| Cobalt Core | Legibility at a glance | In its store screenshots, interface elements are outlined and the key readouts are easy to pick out. Where things sit on the ships matters as much as the numbers | Draw the numbers you act on large, Grain and Zeal first, on plain grounds |
| Wildfrost | Cute art over grim systems | Cute companions with stat icons on each card, including a countdown to when the card acts, in a hostile winter setting | The clean board looks warm and sincere, and the dread comes from decay, not from how the board starts |

## The look

The art reads as Mao-era propaganda at a glance and as something worse the longer you look ([ADR 0015](adr/0015-art-direction.md)). The sun every poster turns toward is a vast lidless eye; its rays end in pale hands; crowds share one blank, smiling face; shadows have too many arms. Nothing names a real nation: no emblems on the flags, no stars, no leaders, no slogans, no characters. The interface stays plain ink and paper so the art carries the dread, and the dark room around the table (one weak lamp, eyes beyond it) carries it during play.

Five pages are the exception. On them the interface is part of the painted room:

- The state store and the black market are rooms with a sign, frames, clipboards, a bell, a curtain and a door ([ADR 0044](adr/0044-the-store-is-a-room.md)). The words stay the engine's, in dark ink on calm paper.
- The title is built as its poster. On its red banner the words are gold and paper inside a line of ink, as a banner's are ([ADR 0045](adr/0045-the-title-is-its-poster.md)).
- The table is a brigade office desk under glass ([ADR 0046](adr/0046-the-table-is-a-desk-under-glass.md)). What the office tells you is pressed under the glass; what is in play lies on it. Every control is an object at the player's right hand with its words on a label. The meters are paper gauges in brass holders along the desk's rack, with a grain sack by Famine and a suggestion box by Denunciation.

- The first-launch pages (the content note, the family's name and the Arrival page) happen at that same desk, before the game, at the household register ([ADR 0051](adr/0051-the-arrival-begins-at-the-register.md)). The name is written on the register's line, the offered names are seals in a tray, the lot cup is Random, the stamp is Confirm, and the content note is a notice folded under the paperweight.

On these pages a control moves as its object when used and never holds back its command. The desk's loose objects answer a click with a small motion and do nothing else.

## Commons' answers

**Table.** The screen is the play area, not a whole table seen from above, as in Hearthstone and MTGO. The two villagers sit along the top as registration cards with their name, card count, role and last words. Each has a lane in front of them where their current play lands. Your hand lies along the near edge, and your own play lands in a lane above it. The landlord's card has a wooden LANDLORD placard.

**Scoring.** Each play is written into a work-point ledger, one row per play, in a narrow ledger book on the right. A row shows the hand type, then Grain in wheat ochre times Zeal in vermilion, then a red ink stamp with the total. Modifiers add their steps to the row one at a time, so you see what changed the score. The Set's progress is tallied at the foot of the page against the Quota, the way an accountant totals a sheet.

**Cadres.** Cadres are portrait cards pinned to a notice board, in slot order from left to right. A Cadre's pin flashes when it changes a score.

**Colors as labels.** Grain is wheat ochre, Zeal is vermilion stamp ink, and coupons are ration-paper green. The landlord is lacquer red with gold trim. Every other surface is warm cream paper, with ink-black text and lines. No color is reused for a second meaning.

**Texture.** Printed poster and paper grain, with slight print misregistration on large color blocks. There is no CRT frame. The dread layers ([ADR 0018](adr/0018-escalating-corruption.md)) bleach, crack or redact this paper, so it has to read as paper first.

**Meters.** Famine and Denunciation are paper gauges on the desk's rack. The wall roster of names and the posters and eyes on the wall are the dread layers that grow with them.

**Type.** A condensed poster face for titles and numbers, and a plain readable face for rules text. Both must be licensed for embedding; `docs/DEPENDENCIES.md` records the faces chosen.

## Reusing screens

New screens reuse the existing screens' parts through `ui/screens/screen_kit.gd` rather than having a layout of their own.
