class_name DealMoments
extends Control
## What a deal shows before the bid, on the empty trick pile: cards a boss sets aside, and
## the kitty an information Cadre reveals. A boss Set's first deal plays after the opening
## replay. Reduced motion, a replay or a skip keep only the end state.

## Font size of the stamped word at the standard text size.
const WORD_SIZE: int = 34
## Outline width of the stamped word, in pixels.
const WORD_OUTLINE: int = 10
## Font size of the note at the standard text size.
const NOTE_SIZE: int = 18
## Paper padding of the note, in pixels: the words' ink sits one room inside the paper's
## printed rule on all four sides, and the note grows sideways to fit.
const NOTE_PADDING: int = 22
## Gap between the lowest laid card and the note below it, in pixels.
const NOTE_GAP: float = 12.0
## Seconds the set-aside cards lie face up before they leave.
const ASIDE_SHOW: float = 1.4
## Y position the set-aside cards are swept to, above the screen on the board's centre line.
const OFF_TABLE_Y: float = -240.0
## Seconds the queue is held after the sweep, so the next beat does not start on it.
const MARGIN: float = 0.12

## Key (Quota and round) of the round whose set-aside a table last played or passed over, so a
## rebuilt table never plays it twice. Cleared by forget().
static var shown: String = ""

var _controller: RunController
var _pile: TrickPile
var _hand_view: HandView
var _player: EventPlayer
var _word: Label = Label.new()
var _note: PanelContainer = PanelContainer.new()
var _note_text: Label = Label.new()
var _beat: Tween = null
## True while the kitty that only the player sees lies on the pile.
var _kitty_shown: bool = false
## True while set-aside cards lie on the pile, until they are swept.
var _laid: bool = false
## The kitty last laid on the pile in the round, to lay back after a set-aside beat.
var _kitty: Array[CardInstance] = []
## The Quota and round in progress, as the events name them.
var _quota: int = 0
var _round: int = 0
## The round's set-aside cards while the table replays the Set on opening; after_replay()
## plays them.
var _owed: Array[CardInstance] = []
## True once the opening replay is over.
var _joined: bool = false


## Forgets the round last played, as a run starts or is left.
static func forget() -> void:
	shown = ""


## Marks the round in progress of a run continued from its save as played: its deal was made
## before the run was left, so its set-aside does not play as the table opens.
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


## Adds this node over the whole screen, under the moments layer so a call-out dims it too.
func place(screen: Control, moments: TableMoments) -> void:
	screen.add_child(self)
	screen.move_child(self, moments.get_index())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Connects the deal's moments to the run's controller, the trick pile, the hand and the event
## queue, and acts out each event the queue releases.
func setup(
	controller: RunController, pile: TrickPile, hand_view: HandView, player: EventPlayer
) -> void:
	_controller = controller
	_pile = pile
	_hand_view = hand_view
	_player = player
	player.played.connect(func(event: RunEvent) -> void: on_event(event, player.flushing))


## Acts out `event`; `quiet` keeps only the end state.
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
			# The kitty's own reveal follows at once and takes the pile, as do set-aside cards
			# still there (the bid was hurried through the beat).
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


## Called once the table has replayed the Set so far: plays the round's set-aside if no table
## has played it yet, as for a boss Set's first deal.
func after_replay() -> void:
	_joined = true
	var cards: Array[CardInstance] = _owed
	_owed = []
	if cards.is_empty() or shown == _key_of(_quota, _round):
		return
	shown = _key_of(_quota, _round)
	if _moves():
		_set_aside(cards)


## The note's text while it shows, for tests.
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
	# A kitty already laid, as after the opening replay, is put back once the beat is over.
	var laid_kitty: Array[CardInstance] = []
	if _kitty_shown:
		laid_kitty = _kitty.duplicate()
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
	if not laid_kitty.is_empty():
		_beat.tween_interval(UiMotion.PRESETS.sweep + MARGIN)
		_beat.tween_callback(_see_kitty.bind(laid_kitty))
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
	var note_top: float = _pile.global_position.y + _pile.reach_below() + NOTE_GAP
	# Under the word, which sits where the kitty's name does.
	var note_center_x: float = KittyShow.label_at().x
	_note.position = Vector2(note_center_x - _note.size.x / 2.0, note_top) - global_position
	_note.visible = true


## Pads the note so the ink of its words sits one room inside the paper's printed rule on
## every side; the note is as tall as NOTE_PADDING makes it.
func _pad_note() -> void:
	var font: Font = _note_text.get_theme_font("font")
	var px: int = _note_text.get_theme_font_size("font_size")
	var line: TextLine = TextLine.new()
	line.add_string(_note_text.text, font, px)
	var ink: Rect2 = TypeInk.box(line.get_rid())
	# Space between the line's box and its ink: left, top, right, bottom.
	var ink_gap: Vector4 = Vector4(
		ink.position.x,
		font.get_ascent(px) + ink.position.y,
		line.get_size().x - ink.end.x,
		font.get_descent(px) - ink.end.y
	)
	# Distance from the paper's edge to the ink on every side.
	var ink_inset: float = NOTE_PADDING + (ink_gap.y + ink_gap.w) / 2.0
	var paper: StyleBox = _note.get_theme_stylebox("panel")
	paper.content_margin_left = ink_inset - ink_gap.x
	paper.content_margin_top = ink_inset - ink_gap.y
	paper.content_margin_right = ink_inset - ink_gap.z
	paper.content_margin_bottom = ink_inset - ink_gap.w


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


## The deck cards named by ID in `event`, as the deal made them.
func _cards(event: RunEvent) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	for card_id: int in event.listed():
		if card_id < Deck.SIZE:
			cards.append(_controller.table.deck_card(card_id))
	return cards
