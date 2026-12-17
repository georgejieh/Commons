class_name RoomParts
extends Resource
## The painted parts that a page built as a room is made of, by name. A sprite is loaded only
## when a page draws it.

## A gilt frame around paper, for a Cadre on the shelf.
const FRAME: String = "frame"
## A clipboard's board and paper; its clip is drawn separately.
const CLIPBOARD: String = "clipboard"
## A wooden sign on two chains.
const SIGN: String = "sign"
## A framed cork board.
const BOARD: String = "board"
## A wooden rail screwed to the wall.
const RAIL: String = "rail"
## One cubbyhole under the back shelf.
const CUBBY: String = "cubby"
## A green price tag on a string.
const TAG: String = "tag"
## A price tag for an item that cannot be bought.
const TAG_SPENT: String = "tag_spent"
## A riveted paper label, for the words of a control in a cubbyhole.
const LABEL: String = "label"
## A label whose control is off.
const LABEL_SPENT: String = "label_spent"
## The counter's bell.
const BELL: String = "bell"
## The bell with its button down.
const BELL_PRESSED: String = "bell_pressed"
## A red curtain half drawn over the dark.
const CURTAIN: String = "curtain"
## The curtain drawn open.
const CURTAIN_OPEN: String = "curtain_open"
## A card box.
const BOX: String = "box"
## The card box with its lid up.
const BOX_OPEN: String = "box_open"
## An ink pad with the seal on it.
const PAD: String = "pad"
## The ink pad with the seal lifted off it.
const PAD_LIFTED: String = "pad_lifted"
## The coupon booklet on its nail.
const BOOKLET: String = "booklet"
## A bulldog clip.
const CLIP: String = "clip"
## A drawing pin's head.
const PIN: String = "pin"
## A low rack for cards.
const RACK: String = "rack"
## A wire stand for leaflets.
const STAND: String = "stand"
## A small easel.
const EASEL: String = "easel"
## The door, half open.
const DOOR_HALF: String = "door_half"
## The door, wide open.
const DOOR_WIDE: String = "door_wide"
## The door, closed.
const DOOR_CLOSED: String = "door_closed"
## The arrow boards of the title's signpost: five planks.
const PLANKS: PackedStringArray = ["plank_1", "plank_2", "plank_3", "plank_4", "plank_5"]

## The title's cream cloth lit by the sun, cut to lie over the cloth in the painting.
const CLOTH_GLOW: String = "cloth_glow"
## "New Run" brushed on the title's cloth: ink only, laid over the cloth in any of its states.
const CLOTH_WORDS: String = "cloth_words"
## The same lettering with the lit cloth's weave showing through the ink.
const CLOTH_WORDS_LIT: String = "cloth_words_lit"
## The game's name brushed in gold on the title's banner: paint only, laid over the banner in
## the painting.
const NAME: String = "name"
## The demo's street sticker over the title's sun: a blank teal field in a die-cut border,
## scuffed, stained and torn, for the demo's words to be set on.
const STICKER: String = "sticker"
## The household's file card, stamped in red, for the title's signpost.
const FILE_CARD: String = "file_card"

## The rubber stamp on its ink pad (Play), resting on the pad.
const STAMP: String = "stamp"
## The stamp lifted off the pad.
const STAMP_LIFTED: String = "stamp_lifted"
## The enamel mug (Pass), upright.
const MUG: String = "mug"
## The mug tipped as the hand comes to it.
const MUG_TIPPED: String = "mug_tipped"
## The reading spectacles (Hint), folded.
const SPECTACLES: String = "spectacles"
## The spectacles open.
const SPECTACLES_OPEN: String = "spectacles_open"
## The rules booklet (Rules), shut.
const RULE_BOOK: String = "rule_book"
## The rules booklet with its cover lifted.
const RULE_BOOK_OPEN: String = "rule_book_open"
## The sorting tile (Sort), plain face up.
const TILE: String = "tile"
## The sorting tile turned to its red-banded face.
const TILE_TURNED: String = "tile_turned"
## The seed dish (Sit out), full.
const DISH: String = "dish"
## The seed dish down to husks.
const DISH_HUSKS: String = "dish_husks"
## The stone paperweight on the Campaigns.
const PAPERWEIGHT: String = "paperweight"
## The pencil in the ledger's gutter.
const PENCIL: String = "pencil"
## The office keys on their hook (Menu), hanging still.
const KEYS: String = "keys"
## The keys swung as the hand comes to them.
const KEYS_SWUNG: String = "keys_swung"
## The grain sack by the Famine gauge.
const SACK: String = "sack"
## The suggestion box by the Denunciation gauge.
const SUGGESTION_BOX: String = "suggestion_box"
## The ledger's open, ruled page.
const LEDGER_PAGE: String = "ledger_page"
## A villager's red-ruled registration card.
const CARD: String = "card"
## The landlord's wooden placard, hung from the card's clip.
const PLACARD: String = "placard"
## The desk calendar on the rack, its leaf showing the run's place.
const CALENDAR: String = "calendar"
## A strip of paper under the glass, carrying the line that says what the player is.
const STRIP: String = "strip"
## A torn scrap of paper, for what a villager says.
const SCRAP: String = "scrap"

## The household register lying open on two blank pages.
const REGISTER: String = "register"
## The wooden tray of name seals: three rows of eight empty compartments.
const SEAL_TRAY: String = "seal_tray"
## A name seal seen from above: a paper face in a red rim, the block's front face below it.
const SEAL: String = "seal"
## The cup of lot sticks (Random).
const LOT_CUP: String = "lot_cup"
## The lot cup with one stick drawn up.
const LOT_CUP_DRAWN: String = "lot_cup_drawn"
## The content note folded away: a small slip with a printed red rule.
const NOTICE_SLIP: String = "notice_slip"
## The content note open: a sheet with a printed red border.
const NOTICE: String = "notice"

## Every part by its name.
@export var parts: Dictionary[String, RoomPart] = {}
