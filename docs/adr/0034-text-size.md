# ADR 0034: Text size

- Status: Accepted (2026-11-17). Revised 2026-11-26: layout rules 1 to 10 added as screens proved full.

## Context

The game needs larger text for players who need it, and a test that every screen shows its longest strings without clipping at the largest size. The interface is laid out on a 1920x1080 canvas that stretches to the window. Font sizes come from three places: the type scale in `data/ui/ui_style.tres`, the theme built from it, and about a hundred sizes set by the pieces themselves. Some text is printed inside art of a fixed size, so the decision must say what happens to it.

## Decision

- **Three sizes: Standard, Large and Largest**, which multiply every font size by 1.0, 1.15 and 1.3. The factors are `text_scales` in `SettingsParams` (`data/settings/default_settings.tres`). The setting is `text_size`, starts at Standard and sits under Display on the settings sheet. A larger factor does not fit: the seats, the action bar and the ledger share one screen with the hand.
- **One function sets every size.** `TextSize.px(base)` (`ui/theme/text_size.gd`) returns the size to draw at. The theme and every piece ask it, and a test fails on a font size set any other way.
- **A floor.** Nothing the player reads is under `least_text_px` (14) on the canvas, at any size.
- **Paper grows; print fits.** Text on paper that takes its size from its words grows by the whole factor: tooltips, keyword slips, the cheat sheet, tutorial slips, notices, speech, the ending and menus. Text printed inside fixed art (a name plate, a badge, a shop card's rules box) grows as far as its box allows, is never smaller than at Standard, and never clips.
- **Art is not text.** Rank glyphs, suit pips, seals and stamps keep their size.
- **It applies without a restart.** The settings sheet shows the new size at once, and the screen under it is rebuilt when the sheet closes. The table mid-round is the exception: rebuilding it would lose a need being set, an open reading picker and plays not yet acted out. Its themed text changes at once and its own pieces take the new size at the next deal, and the sheet says so while a round is in play.

### What "without clipping" means in the test

At each size, at 1920x1080 and at 1280x800 (the Steam Deck's screen, [ADR 0036](0036-minimum-spec.md)):

- Every visible control sits inside the visible area.
- No line is wider than its box, and no wrapped text has more lines than its box shows. Text in a scroll area is checked for width only.
- Each paper that prints one item of a family (Cadre, Campaign, Directive, Reform, debuff, envelope, ending, notice, tutorial step, villager line) is checked with every item of that family.
- A table test puts the longest of everything on the table and checks every pair of pieces against each other, since the per-control check cannot see overlap.

### Layout rules for full screens

Where the rules above leave no room, these give way in order:

1. Display type of 40 px or more (titles, headlines, the ending's title) does not grow.
2. On a page that would overflow, the outer margin and the gaps between rows shrink first, to no less than 24 px of margin and half of each gap.
3. Print fits: text in a fixed box fits down, never below its Standard size.
4. Prose scrolls on its own paper (the ending's story, the cheat sheet, the settings sheets). Their buttons stay on screen, and the scroll follows focus, arrow keys and the stick.
5. A shop never scrolls: everything for sale is on screen. If rules 1 to 3 do not make room, the shop's rules boxes and Directive documents count as fixed boxes and fit down.
6. The rules in force are on a slip under the right seat, as the Campaign tray is under the left one. The slip's room runs from the right seat's foot to the top of the action column.
7. A slip that does not fit steps down one form at a time: in full; by name, with a line that points to the Rules sheet; by name with the type fitted down; counted (wild ranks line, how many rules are in force, and the pointer). It never shows some rules in full and others by name. The Rules sheet always shows every rule in full (`ui/table2d/debuff_strip.gd`).
8. In the left column, dressing gives way before information. When the seat, the Campaign tray and the brigade notice do not all fit, the tray drops its heading, then the notice is taken down until there is room. If an armed Campaign still does not fit after rule 9, what a Cadre reveals about the left seat is put away until the Campaign is used or cancelled.
9. What a Cadre reveals about a seat is print across the sheet's whole width under the portrait, and its type fits down, never below Standard, before the slip is counted.
10. The prompt over the action buttons has a box as tall as its tallest prompt at Standard. A prompt that would stand taller at a larger size fits its type down into that box, never below Standard, so the action column never grows and the right column gains the room.

Never: a clipped line, text below its Standard size, or art made smaller. A rule's full text is always one key away, and the slip always shows that rules are in force.

## Consequences

- `SettingsParams` has `text_size`, `text_scales` and `least_text_px`. Settings files without the key load at Standard.
- `tests/integration/test_steam_deck_layout.gd` runs at every size and on both screens. `tools/playtest.gd` and `tools/demo_screenshots.gd` take `--text-size`.
- Rejected: a strip that always shows every rule in full (no place holds three debuffs, the table's rules and the wild ranks at any size); names only, always (a new rule would need a sheet to read); scaling the whole canvas with `content_scale_factor` (it enlarges art and layout, so a larger size shows less of a full table); a slider (every value would need the same proof); leaving fixed boxes at Standard (most of the table's text would not change); putting the right seat's intel away to make room (the player paid for it).
