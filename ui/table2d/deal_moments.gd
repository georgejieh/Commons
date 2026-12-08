class_name DealMoments
extends Control
## What a deal shows the player before the bid (ADR 0043), on the trick pile while it is
## still empty. Cards a boss sets aside rise from the hand and lie face up under a stamped
## word and a note naming them, then are swept off the table: they are out of the round,
## and the rules slip names them from then on. The kitty an information Cadre shows lies
## face up where the kitty is revealed, under a note that only the player sees it, until
## the seat is chosen and the kitty's own reveal takes the pile.
## A boss Set's first deal is made before the table opens, which replays it without motion;
## once the replay is over, the set-aside beat plays for it then, over the kitty if one
## lies there, which is laid back after the sweep. Each round's set-aside is played once: a
## rebuilt table does not play it again, and a run continued from its save does not play
## the round it resumes in. Reduced motion, a replay of a round already shown or a skip
## drop the set-aside beat, whose cards the slip still names, and lay the kitty there still.

## The stamped word's type at Standard.
const WORD_SIZE: int = 34
## The stamped word's outline, in pixels.
const WORD_OUTLINE: int = 10
## The note's type at Standard.
const NOTE_SIZE: int = 18
## The note's paper padding over and under its line, in pixels: the words' ink stands one
## room inside the paper's printed rule on all four sides, as much as this leaves over and
## under it, and the note grows sideways for it (fix 12: 7 px at the sides, 12 to 15 over
## and under).
const NOTE_PADDING: int = 22
## How far under the lowest a laid card can reach the note stands, in pixels, so it never
## covers one.
const NOTE_GAP: float = 12.0
## How long the set-aside cards lie face up before they leave, in seconds.
const ASIDE_SHOW: float = 1.4
## How far above the screen the set-aside cards are swept to, on the board's centre line:
## off the top of the table, away from every seat.
const OFF_TABLE_Y: float = -240.0
## Seconds the queue is held after the sweep, so the next beat does not start on it.
const MARGIN: float = 0.12

## The round whose set-aside a table last played or passed over, by Quota and round, so a
## rebuilt table never plays it twice. A run starting or being left forgets it (forget).
static var shown: String = ""

var _controller: RunController
var _pile: TrickPile
var _hand_view: HandView
var _player: EventPlayer
var _word: Label = Label.new()
var _note: PanelContainer = PanelContainer.new()
var _note_text: Label = Label.new()
var _beat: Tween = null
## True while the kitty the player alone sees lies on the pile.
var _kitty_shown: bool = false
## True while set-aside cards lie on the pile, until they are swept.
var _laid: bool = false
## The kitty last laid on the pile in the round, to lay back after a set-aside beat.
var _kitty: Array[CardInstance] = []
## The Quota and the round in progress, as the events name them.
var _quota: int = 0
var _round: int = 0
## The round's set-aside cards while the table replays the Set on opening, for
## after_replay to play.
var _owed: Array[CardInstance] = []
## True once the opening replay is over.
var _joined: bool = false


## Forgets the round last played, as a run starts or is left.
static func forget() -> void:
	shown = ""


## Takes the round in progress of a run continued from its save as played: its deal was
## made before the run was left, so its set-aside is not played as the table opens.
static func resumed(events: Array[RunEvent]) -> void:
	var quota: int = 0
	var round_index: int = 0
	for event: RunEvent in events:
		if event.type == RunEvent.Type.SET_STARTED:
			quota = event.value
		elif event.type == RunEvent.Type.DEALT:
			round_index = event.value
	shown = _key_of(quota, round_index)


static func _key_of(quota: int, round_index: int) -> String:
	return "%d:%d" % [quota, round_index]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_word.theme_type_variation = CommonsTheme.TITLE
	_word.add_theme_font_size_override("font_size", TextSize.px(WORD_SIZE))
	_word.add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
	_word.add_theme_color_override("font_outline_color", ScreenKit.INK)
	_word.add_theme_constant_override("outline_size", WORD_OUTLINE)
	_word.visible = false
	add_child(_word)
	_note.add_theme_stylebox_override("panel", ScreenKit.paper_style(NOTE_PADDING))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_note_text.add_theme_font_size_override("font_size", TextSize.px(NOTE_SIZE))
	_note_text.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_note_text.add_theme_color_override("font_color", ScreenKit.INK)
	_note.add_child(_note_text)
	add_child(_note)


## Lies over the whole screen, just under the moments layer, so a call-out dims it too.
func place(screen: Control, moments: TableMoments) -> void:
	screen.add_child(self)
	screen.move_child(self, moments.get_index())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Wires the deal's moments to the run's controller, the trick pile, the hand and the event queue,
## and plays each event the queue releases.
func setup(
	controller: RunController, pile: TrickPile, hand_view: HandView, player: EventPlayer
) -> void:
	_controller = controller
	_pile = pile
	_hand_view = hand_view
	_player = player
	player.played.connect(func(event: RunEvent) -> void: on_event(event, player.flushing))


## Acts out event. quiet keeps the end state and drops the show.
func on_event(event: RunEvent, quiet: bool) -> void:
	match event.type:
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT, RunEvent.Type.REDEALT:
			_put_away()
			_kitty = []
			_owed = []
			if event.type == RunEvent.Type.SET_STARTED:
				_quota = event.value
			elif event.type == RunEvent.Type.DEALT:
				_round = event.value
		RunEvent.Type.LANDLORD_CHOSEN:
			# The kitty's own reveal follows at once and takes the pile, and so do set-aside
			# cards still lying there, as when the bid was hurried through the beat.
			if _kitty_shown or _laid:
				_pile.clear()
			_put_away()
			_kitty = []
		RunEvent.Type.CARDS_SET_ASIDE:
			if not _joined:
				_owed = _cards(event)
				return
			shown = _key_of(_quota, _round)
			if not quiet and _moves():
				_set_aside(_cards(event))
		RunEvent.Type.KITTY_SEEN:
			_see_kitty(_cards(event))


## The table has replayed the Set so far. A set-aside of the round in progress that no
## table has played, as a boss Set's first deal's, plays now.
func after_replay() -> void:
	_joined = true
	var cards: Array[CardInstance] = _owed
	_owed = []
	if cards.is_empty() or shown == _key_of(_quota, _round):
		return
	shown = _key_of(_quota, _round)
	if _moves():
		_set_aside(cards)


## The note's words while it shows, for tests.
func note_text() -> String:
	return _note_text.text if _note.visible else ""


## True while the kitty the player alone sees lies on the pile, for tests.
func kitty_shown() -> bool:
	return _kitty_shown


## True when the set-aside beat may play: motion is on and the table is paced.
func _moves() -> bool:
	return not UiMotion.reduced() and _player.step > 0.0


func _set_aside(cards: Array[CardInstance]) -> void:
	if cards.is_empty():
		return
	# A kitty already laid, as after the opening replay, comes back once the beat is over.
	var kitty: Array[CardInstance] = []
	if _kitty_shown:
		kitty = _kitty.duplicate()
	_put_away()
	_pile.clear()
	_pile.show_play(cards, _hand_view.global_position + _hand_view.size / 2.0)
	var names: PackedStringArray = []
	for card: CardInstance in cards:
		names.append(CardName.of(card))
	var boss: String = _controller.texts.modifier_name(_controller.items.boss())
	_show_words(
		tr("table.set_aside_word"),
		tr("beat.set_aside").format({"name": boss, "cards": ", ".join(names)}),
	)
	_beat = create_tween()
	_beat.tween_interval(ASIDE_SHOW)
	_laid = true
	_beat.tween_callback(_sweep)
	_beat.tween_callback(_hide_words)
	if not kitty.is_empty():
		_beat.tween_interval(UiMotion.PRESETS.sweep + MARGIN)
		_beat.tween_callback(_see_kitty.bind(kitty))
	_player.hold(ASIDE_SHOW + UiMotion.PRESETS.sweep + MARGIN)


func _see_kitty(cards: Array[CardInstance]) -> void:
	if cards.is_empty():
		return
	_put_away()
	_pile.clear()
	_pile.show_play(cards, KittyShow.deal_from())
	_show_words(tr("keyword.kitty.name"), tr("table.kitty_seen"))
	_kitty_shown = true
	_kitty = cards


func _show_words(word: String, note: String) -> void:
	_word.text = word.to_upper()
	_word.reset_size()
	_word.position = KittyShow.name_at(_word)
	_word.visible = true
	UiMotion.stamp(_word)
	_note_text.text = note
	_pad_note()
	_note.reset_size()
	var below: float = _pile.global_position.y + _pile.reach_below() + NOTE_GAP
	# Under the word, which stands where the kitty's name does.
	var middle: float = KittyShow.label_at().x
	_note.position = Vector2(middle - _note.size.x / 2.0, below) - global_position
	_note.visible = true


## Pads the note so its words' ink stands one room inside the paper's printed rule at every
## side, the note as tall as NOTE_PADDING makes it.
func _pad_note() -> void:
	var font: Font = _note_text.get_theme_font("font")
	var px: int = _note_text.get_theme_font_size("font_size")
	var line: TextLine = TextLine.new()
	line.add_string(_note_text.text, font, px)
	var ink: Rect2 = TypeInk.box(line.get_rid())
	# Between the line's box and its ink: left, over, right and under.
	var bare: Vector4 = Vector4(
		ink.position.x,
		font.get_ascent(px) + ink.position.y,
		line.get_size().x - ink.end.x,
		font.get_descent(px) - ink.end.y
	)
	# How far in from the paper's edge the ink stands at every side.
	var room: float = NOTE_PADDING + (bare.y + bare.w) / 2.0
	var paper: StyleBox = _note.get_theme_stylebox("panel")
	paper.content_margin_left = room - bare.x
	paper.content_margin_top = room - bare.y
	paper.content_margin_right = room - bare.z
	paper.content_margin_bottom = room - bare.w


func _sweep() -> void:
	_laid = false
	_pile.sweep(Vector2(TableDesk.centre_x(), OFF_TABLE_Y))


func _put_away() -> void:
	UiMotion.end(_beat)
	_beat = null
	_hide_words()
	_kitty_shown = false
	_laid = false


func _hide_words() -> void:
	_word.visible = false
	_note.visible = false


## The deck cards an event names by ID, as the deal made them.
func _cards(event: RunEvent) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	for card_id: int in event.listed():
		if card_id < Deck.SIZE:
			cards.append(_controller.table.deck_card(card_id))
	return cards
