# ADR 0035: Keys the player can change, and nothing told by colour alone

- Status: Accepted (2026-11-17). Revised 2026-12-05: words keep a contrast floor under the dark post-processing pass.

## Context

Players need to remap the keys, and the game must be playable without colour. A full run has to be playable in grayscale with reduced motion and the largest text size ([ADR 0034](0034-text-size.md)). The decision has to say which keys can change, what happens when two actions want one key, whether the gamepad is included, and how a grayscale run is played and judged.

Most state already has words or a shape: the four suits differ in shape, the jokers are labelled Small and Big, the landlord has a tag, audit verdicts are written out, and a confiscated Cadre is crossed through. Three states were told by colour alone:

| Where | What only the colour said |
| --- | --- |
| Card count on a seat (`ui/table2d/seat_panel.gd`) | Red ink was the only warning that a player is down to two cards or fewer |
| A hinted card (`ui/cards/card_view.gd`) | A gold edge, where a selected card has a red one and a lift |
| The tutorial slip refusing a click under reduced motion (`ui/tutorial/tutorial_slip.gd`) | A red border; without reduced motion the slip pulses |

## Decision

### Keys

- The table actions' keys can be changed. `KeyBindings` (`game/input/key_bindings.gd`) lists them: Play, Pass, Hint, Sort, Rules, Campaign tray, Deck, Select, cursor left and right, and Sit out. Menu keys cannot change: `ui_accept` and `ui_cancel` keep Enter and Escape, and the Controls page backs out on Escape and presses the focused button on Enter, so no set of bindings locks a player out of it.
- An action has one bare key, held as a physical keycode so it sits in the same place on any layout. The Controls page shows the label printed on that key in the player's layout (`DisplayServer.keyboard_get_label_from_physical`).
- A key already in use swaps: binding Hint to S when Sort has S gives Sort the key Hint had. No action is left without a key and no key does two things.
- Any key but Escape can be bound. Escape cancels the capture, and a modifier pressed alone is refused. Keys the menus also use, such as Enter and the arrows, are allowed.
- The Controls page (`ui/screens/controls_page.gd`) is a page of its own, opened from the settings sheet at the title and in the pause menu. It lists each action with its key and its gamepad button. Pressing a key's ticket waits for the next key press, so the Enter that pressed the ticket is not taken as the answer. A button restores the defaults. Changes apply at once.
- Bindings are saved in `settings.cfg` under a `keys` section, one physical keycode per action. A value that is missing, not a key, Escape or a modifier falls back to that action's default. If two actions end up on one key, every binding returns to its default.
- The gamepad is listed, not remapped. The page names each button as the Steam Deck prints it.

### Colour

Hue alone never tells the player anything they need: each state also has words, a shape, a position or a size.

- Few cards: a seat reads "Only 2 cards" at two and "Last card" at one, besides the red ink.
- Hint: a hinted card gets a pencilled tick (`HintTick`) as well as its gold edge. The tick stays when the card is also selected, armed or under the cursor.
- Tutorial refusal under reduced motion: the slip gets a cross in its corner as well as the border.
- Fading stays for a button that cannot be pressed and for older plays on the trick pile. A faded button looks the same in grayscale, pressing it does nothing, and an older play also lies under the newer one.

### Grayscale runs

`tools/playtest.gd` and `tools/demo_screenshots.gd` take `--grayscale` (a full-screen grayscale pass), `--reduced-motion` and `--text-size N`. Grayscale is a test fixture, not a setting. The cloud playtest runs a second walk with all three on and passes on the same terms as the first: no misclick, no hand mismatch, no missing button, no script error.

### Words keep a floor in the dark

The full-screen pass darkens the board as corruption rises, and it could take words under a readable contrast. `ReadingLight` (`ui/table2d/reading_light.gd`) tells the pass where the reading papers lie: every control's label, Menu's, the calendar, the Quota, the coupons and the ledger's page. There the pass's light goes no lower than 0.6 of full, and its grain and misregistration no further than on a clean board. Nothing changes at a clean stage 0. `tests/integration/test_reading_light.gd` computes the contrast from the colours against floors of 4.5:1 for a ready control's words and 3:1 for the other papers.

## Consequences

- A player who uses only a gamepad cannot change its buttons. Every action is also a clickable button, and the keyboard can be remapped. Pad remapping would need a second section in the file beside `keys` and the same capture.
- The Controls page is the first place the game shows its keys. Key names come from the engine and the layout, not the string table. Xbox, PlayStation and Switch pads see the Deck's button names.
- A shop button faded for a full Cadre shelf or Campaign tray does not say why it is refused.
- The grayscale walk covers the demo's rounds, the shops and the staged screens, not a whole run.
- A new action needs a default key, a row on the page and a string, or the page's test fails.
- Tests cover each fix, a remapped key moving the action at the table and in the Campaign tray, the picker answering only to menu keys, a swap on a clash, survival across a restart, and a row for every action.
- Rejected: remapping the gamepad (outside the scope asked for); leaving a clashing action unbound (the player must then notice); binding by letter, not position (letters move on other layouts); a grayscale or high-contrast setting (the need is play without colour, not a second look); a contrast floor for faded buttons (inactive controls are outside WCAG's non-text contrast requirement, and a floor would mean redrawing every ticket).
