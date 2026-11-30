# Taste, as checks

Taste is not a feeling to wait for. It is a small number of decisions made once and then held everywhere, and most of it can be passed or failed on a frame. These checks add to [review.md](review.md) and never replace `art/STYLE.md`. Where a check comes from someone else's published guidance the source is named; the rest are this project's own rules.

## One source, one hand

A set of pieces looks designed when it was plainly made together.

- **One approved picture comes first.** A page's props are cut from one concept, never painted one at a time and assembled (SpriteCook's UI-kit skill). Ours is the concept the owner picked. A new prop for an old page is painted with that page's concept as its reference.
- **One light, one line, one wear.** Every prop on a page is lit from the same side and has the same ink weight (SpriteCook), and is as worn as its neighbours (`art/STYLE.md`). Put two props side by side at full size: if one looks newer, sharper or lit from elsewhere, it fails.
- **Art holds no words.** Images carry no text but a logotype, because text in a picture cannot be resized or have its contrast corrected (XAG 102). Our lettering is always the engine's, on calm paper, so it follows the text size.
- **Parts that stretch are nine-sliced.** A frame, a label, a board or a rail keeps its corners at their size and its edges at their thickness at every width. Things (a bell, a seal, a box) are never stretched; they are drawn at one size or scaled whole (SpriteCook: borders for parts that scale, none for icons and decorations).
- **Cut edges are checked on two grounds.** Look at each cut part at its real size and enlarged, over a light ground and a dark one. A fringe of the key colour, a halo, a broken outline or a stray speck fails it (SpriteCook's cleanup skill).

## Words set in their paper

The owner caught this on the store's sign after two rounds of builders and a lead had passed it, so it is checked object by object, on a crop at full size, never on the whole frame.

- Words stand in the calm middle of what holds them: centred on a thing that is itself symmetrical (a hanging sign, a tag, a plate), set left on a document. Never left where a container happened to put them.
- The clear distance to the paper's edge or its printed rule is even left and right, and no smaller under the words than over them. A heavy line needs more room under its feet than a light line needs over its head.
- Nothing printed touches or crosses a rule, a corner notch, an eyelet, a clip or a pin.
- Measure it: read the pixel gaps off the crop and write them down. Two gaps that should match and differ by more than a few pixels are a fault.

## A control is a family

- Every kind of control has all its states drawn and forced: at rest, under the pointer, holding focus, pressed, disabled (SpriteCook: one group per interaction, with distinct states). Focus is as plain as hover, and neither is told by colour alone.
- Every control of one kind answers in the same way. If one tag swings, every tag swings.
- A disabled control still reads: its words stay legible, and it says why where the game knows why.
- What can be pressed is large and stands clear of its neighbours (Game Accessibility Guidelines). Two things that can be pressed never touch.
- Every menu works with whatever the table is played with: mouse, keys or pad (Game Accessibility Guidelines).

## Numbers for reading

Measure these; do not judge them from a shrunken frame. The figures are the Xbox Accessibility Guidelines' for a PC at 1080p (XAG 101 for size, 102 for contrast).

- **Size.** Text the player must read is at least 18 px tall, measured on the frame from the lowest descender to the highest ascender. That is a height of drawn letters, not a font size. The game's own floor, `least_text_px`, is a font size of 14 and is lower: our rule is that only a label repeating what something else already says may sit between the two.
- **Larger text.** Whatever the size chosen, nothing is lost: no line cut, no control pushed off, a heading still plainly a heading. The guideline asks for text that can be doubled; our largest size is 1.3 times Standard, and fitted text can shrink back toward Standard. That shortfall is known and is the owner's to weigh, not something a screen may quietly add to.
- **Contrast.** 4.5 to 1 for text and for anything the player must tell apart. 3 to 1 for large text (36 px tall or more), large shapes and the words on a disabled control. Over paint or grime, measure against the lowest-contrast patch the text crosses, and do it at every corruption stage the art has, since no one stage is sure to be the worst.
- **Paragraphs.** More than two lines of running text: no more than 80 characters a line, not counting spaces, set left for English and never centred or justified.
- **Colour alone.** No signal the player needs is carried by colour alone; it has a word, a shape or a pattern as well (Game Accessibility Guidelines). The grayscale walk is our check. It is not a colour-vision simulation, which the guideline also recommends: red against green is the pair most people with a colour-vision deficiency cannot tell apart, so look at any such pair twice.

## Looking properly

- Read one part of the frame closely before the whole (Impeccable). A crop at full size shows what a shrunken frame hides.
- Name what is wrong in the screen's own terms and with a number ("the tag's words sit 4 px from its edge; 12"), never "make it pop" (Impeccable: a named vocabulary instead of adjectives).
- For a loop or an answer, compare its last frame with its first: it ends where it began, nothing flickers for one frame, and what should stand still stood still (SpriteCook's animation skill).

## Not used, and why

- **Saliency models** ("where does the eye land first"). None was found that runs locally and whose licence plainly allows our use. The one-hero check stays a squint and a second reader.
- **Anything paid or hosted.** The owner's rule: read what a product teaches, do not depend on it.

## Sources

Opened on 2026-11-29.

- SpriteCook's public agent skills, `github.com/SpriteCook/skills`: generating a set from a reference, UI kits from one concept, cleanup of cut sprites, animation loops. Its product pages say little about layout or feel.
- Xbox Accessibility Guidelines 101 (text display) and 102 (contrast), `learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/101` and `/102`. Console figures are larger: 26 px for text, 52 px for large text.
- Game Accessibility Guidelines, `gameaccessibilityguidelines.com/full-list/`.
- Impeccable, `github.com/pbakaus/impeccable`. It is made for web and phone interfaces; only its method carries over.
