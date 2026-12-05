class_name RoomParts
extends Resource
## The painted parts a page built as a room is made of (ADR 0044), by name. A sprite is
## loaded only when a page draws it.

## A gilt frame round paper, for a Cadre on the shelf.
const FRAME: String = "frame"
## A clipboard's board and paper; its clip is drawn apart.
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
## A price tag nothing can be bought with.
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
## The arrow boards of the title's signpost, five planks sawn by hand.
const PLANKS: PackedStringArray = ["plank_1", "plank_2", "plank_3", "plank_4", "plank_5"]

## The title's cream cloth with the sun's light through it: its lit state, cut to lie
## over the cloth in the painting.
const CLOTH_GLOW: String = "cloth_glow"
## "New Run" lettered on the title's cloth by brush: ink alone, laid over the cloth in
## any of its states.
const CLOTH_WORDS: String = "cloth_words"
## The same lettering with the lit cloth's weave drawn through its ink.
const CLOTH_WORDS_LIT: String = "cloth_words_lit"
## The game's name brushed on the title's banner in gold: paint alone, laid over the
## banner in the painting.
const NAME: String = "name"
## The street sticker stuck over the title's sun in the demo: a blank teal field in a
## die-cut border, scuffed, then stained, then torn, for the demo's words to be set on.
const STICKER: String = "sticker"
## The household's file card, chopped in red, for the title's signpost.
const FILE_CARD: String = "file_card"

## The desk's things (ADR 0046). The rubber stamp on its ink pad, Play; lifted off it.
const STAMP: String = "stamp"
## The same thing in its other state.
const STAMP_LIFTED: String = "stamp_lifted"
## The enamel mug, Pass; tipped as the hand comes to it.
const MUG: String = "mug"
## The same thing in its other state.
const MUG_TIPPED: String = "mug_tipped"
## The reading spectacles, Hint, folded and open.
const SPECTACLES: String = "spectacles"
## The same thing in its other state.
const SPECTACLES_OPEN: String = "spectacles_open"
## The rules booklet, Rules, shut and with its cover lifted.
const RULE_BOOK: String = "rule_book"
## The same thing in its other state.
const RULE_BOOK_OPEN: String = "rule_book_open"
## The sorting tile, Sort, its plain face and its red-banded face.
const TILE: String = "tile"
## The same thing in its other state.
const TILE_TURNED: String = "tile_turned"
## The seed dish, Sit out, full and down to husks.
const DISH: String = "dish"
## The same thing in its other state.
const DISH_HUSKS: String = "dish_husks"
## The stone paperweight on the Campaigns.
const PAPERWEIGHT: String = "paperweight"
## The pencil in the ledger's gutter.
const PENCIL: String = "pencil"
## The office keys on their hook, Menu; swung as the hand comes to them.
const KEYS: String = "keys"
## The same thing in its other state.
const KEYS_SWUNG: String = "keys_swung"
## The grain sack by the Famine gauge.
const SACK: String = "sack"
## The suggestion box by the Denunciation gauge.
const SUGGESTION_BOX: String = "suggestion_box"
## The ledger's open page, ruled.
const LEDGER_PAGE: String = "ledger_page"
## A villager's registration card, red-ruled.
const CARD: String = "card"
## The landlord's wooden placard, hung from the card's clip.
const PLACARD: String = "placard"
## The desk calendar on the rack, its leaf for the run's place.
const CALENDAR: String = "calendar"
## A strip of paper under the glass, as the line that says what you are.
const STRIP: String = "strip"
## A torn scrap of paper, for what a villager says.
const SCRAP: String = "scrap"

## Every part by its name.
@export var parts: Dictionary[String, RoomPart] = {}
