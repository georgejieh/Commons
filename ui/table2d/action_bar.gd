class_name ActionBar
extends Control
## What the player can do on their turn, as things on the desk at their right hand (ADR 0046), each
## lying over its label: the stamp on its pad is Play, the mug Pass, the seed dish Sit out (its
## husks while the player sits out), the spectacles Hint, the tile Sort and the booklet Rules.
## Bidding sets Call or Grab in the stamp's place and keeps the mug for Pass; the opening before the
## first play, where a Campaign may be used, sets Play on there. The selection's reading, or the
## bid, is on a slip on the glass beside them. The place is held at its foot (ADR 0034): a taller
## prompt grows the slip up into the empty glass. The prompt has a box as tall as the tallest prompt
## stands at its Standard type (rule 10): a prompt that would stand taller at a larger text size
## fits its type down into the box, never under Standard. Play, Pass and Sort act on the press and
## answer it within press_time; nothing waits on the answer. The things stand on one grid of two
## columns and three rows: every label the same size, each row's labels on one line, each thing
## centred over its label with its foot thing_foot above it, and the rows as tall whatever is shown,
## so nothing moves when the dish comes or goes. A refused command keeps its label and fades its
## words and never glows. Only the control with the focus glows; the hand's glow gives way to it.

## The labels' type at Standard, one size for every label.
const WORDS_SIZE: int = 22
## How much of the ink a refused command's words keep: at least 4.5:1 on the label's paper,
## about half a ready word's contrast.
const REFUSED_INK: float = 0.72
## The prompt's type at Standard.
const PROMPT_SIZE: int = 24

## The prompt line on the slip: the selection's reading and projected score, or the bid.
var reading: Label = Label.new()
## Plays the selected cards: the stamp, the primary control.
var play: PropButton = ActionBar._thing(RoomParts.STAMP, RoomParts.STAMP_LIFTED)
## Passes the turn: the mug.
var pass_turn: PropButton = ActionBar._thing(RoomParts.MUG, RoomParts.MUG_TIPPED)
## Sits the round out when nothing held can answer the trick: the seed dish; hidden unless
## offered.
var sit_out: PropButton = ActionBar._thing(RoomParts.DISH, RoomParts.DISH)
## Toggles the hint: the spectacles; shown only while the hint setting is on.
var hint: PropButton = ActionBar._thing(RoomParts.SPECTACLES, RoomParts.SPECTACLES_OPEN)
## Cycles how the hand is sorted: the tile, turned at each press; its label names the mode.
var sort: PropButton = ActionBar._thing(RoomParts.TILE, RoomParts.TILE)
## Opens the Rules booklet: the booklet.
var rules: PropButton = ActionBar._thing(RoomParts.RULE_BOOK, RoomParts.RULE_BOOK_OPEN)
## Calls the landlord, or grabs the seat: the stamp, while bidding.
var call_landlord: PropButton = ActionBar._thing(RoomParts.STAMP, RoomParts.STAMP_LIFTED)
## Declines to call the landlord: the mug, while bidding.
var decline: PropButton = ActionBar._thing(RoomParts.MUG, RoomParts.MUG_TIPPED)
## Plays on from the opening before the first play: the stamp, there alone.
var play_on: PropButton = ActionBar._thing(RoomParts.STAMP, RoomParts.STAMP_LIFTED)

var _desk: DeskTop = TableDesk.DESK
var _slip: PanelContainer = RoomKit.panel(RoomParts.STRIP, RoomShadow.Kind.STANDS, Vector4.ZERO)
var _things: GridContainer = GridContainer.new()
## Each place among the things, holding the controls that take it in turn.
var _slots: Array[MarginContainer] = []
var _bidding: bool = false
var _opening: bool = false
## Where the place stands: its left edge, width and foot.
var _held: Rect2 = Rect2()
## How tall the tallest prompt stands at its Standard type; INF until size_prompt().
var _prompt_room: float = INF
var _said: String = ""
## The sort the tile shows.
var _sort_shown: HandView.Sort = HandView.Sort.RANK


static func _thing(rest: String, opened: String) -> PropButton:
	return PropButton.new(rest, opened, PropButton.Opens.ON_HOVER, false, true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	reading.add_theme_font_size_override("font_size", TextSize.px(PROMPT_SIZE))
	reading.add_theme_color_override("font_color", ScreenKit.INK)
	reading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slip.add_child(reading)
	_set_slip_margins(TextSize.least(PROMPT_SIZE))
	add_child(_slip)
	_things.columns = 2
	_things.add_theme_constant_override("h_separation", roundi(_desk.thing_gap.x))
	_things.add_theme_constant_override("v_separation", roundi(_desk.thing_gap.y))
	add_child(_things)
	_things.minimum_size_changed.connect(func() -> void: _stand_things.call_deferred())
	var places: Array[Array] = [
		[play, call_landlord, play_on], [pass_turn, decline], [sit_out], [hint], [sort], [rules]
	]
	var keys: Dictionary[PropButton, String] = {
		play: "action.play",
		pass_turn: "action.pass",
		sit_out: "action.sit_out",
		hint: "action.hint",
		sort: "action.sort",
		rules: "action.rules",
		call_landlord: "action.call",
		decline: "action.decline",
		play_on: "action.play_on",
	}
	for place: Array in places:
		var slot: MarginContainer = MarginContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for button: PropButton in place:
			_button(button, keys[button])
			slot.add_child(button)
		_things.add_child(slot)
		_slots.append(slot)
	for button: PropButton in [play, call_landlord, play_on]:
		button.set_thing_tall(_desk.stamp_tall)
	for button: PropButton in _all():
		button.glow().lit_by = _lit.bind(button)
		button.focus_entered.connect(_relight)
		button.focus_exited.connect(_relight)
	show_sort(HandView.Sort.RANK, false)
	for button: PropButton in [play, pass_turn, sort, call_landlord, decline]:
		# The command goes on the press, and the thing answers it at once.
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.sets_down = true
		button.open_time = _desk.press_time
	# Each thing plays its own motion beside the command (ADR 0046's amendment).
	for button: PropButton in [play, call_landlord, play_on]:
		button.pressed.connect(button.play.bind(ThingMotion.Kind.STAMP))
	for button: PropButton in [pass_turn, decline]:
		button.pressed.connect(button.play.bind(ThingMotion.Kind.MUG))
	sit_out.tooltip_text = tr("action.sit_out_tip")
	sit_out.visible = false
	hint.tooltip_text = tr("action.hint_tip")
	hint.visible = HintSetting.shown()
	Settings.changed.connect(_on_setting)
	show_bidding(false)


func _button(button: PropButton, key: String) -> void:
	button.text = tr(key)
	button.focus_mode = Control.FOCUS_ALL
	button.set_thing_tall(_desk.thing_tall)
	button.foot_gap = _desk.thing_foot
	RoomKit.set_words([button] as Array[Control], WORDS_SIZE)
	var ink: Color = button.get_theme_color("font_color")
	button.add_theme_color_override("font_disabled_color", Color(ink, ink.a * REFUSED_INK))


## Every control among the things, in their places' order.
func _all() -> Array[PropButton]:
	var made: Array[PropButton] = []
	for slot: MarginContainer in _slots:
		for child: Node in slot.get_children():
			made.append(child as PropButton)
	return made


## A control that is not refused glows while it holds the focus, so the keys and the pad
## show where they are, or while the hand is on it and no other control here holds the
## focus. A refused one never glows (RoomGlow.lit).
func _lit(button: PropButton) -> bool:
	if button.has_focus():
		return true
	var holder: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return button.is_touched() and not (holder is PropButton and holder in _all())


func _relight() -> void:
	for button: PropButton in _all():
		button.glow().queue_redraw()


## Stands the place in box: its left edge, width and foot there. The things keep their
## grid under the ledger, each place as wide as half the room for them; the labels' one
## type fits that width, never under Standard. The slip grows upward from the foot.
func hold(box: Rect2) -> void:
	_held = box
	position = box.position
	size = box.size
	var room: float = box.size.x - _desk.things_from
	var cell: float = TableDesk.control_cell(box)
	var fits: Callable = func(tried: int) -> bool:
		for button: PropButton in _all():
			if _label_width(button, tried) > cell:
				return false
		return true
	var words: int = TextSize.fit(WORDS_SIZE, WORDS_SIZE, fits)
	for button: PropButton in _all():
		button.add_theme_font_size_override("font_size", words)
	_stand_rows(cell)
	_things.position = Vector2(_desk.things_from, 0.0)
	_things.size = Vector2(room, 0.0)
	_stand_things()
	_place_slip()


## Each row as tall as its tallest thing, shown or not: the stamp's row stands taller than
## the rest, and a row keeps its height when its dish or its spectacles are hidden.
func _stand_rows(cell: float) -> void:
	for first: int in range(0, _slots.size(), 2):
		var pair: Array[MarginContainer] = [_slots[first], _slots[first + 1]]
		var stand: float = 0.0
		for slot: MarginContainer in pair:
			for child: Node in slot.get_children():
				stand = maxf(stand, (child as PropButton).thing_tall())
		var tall: float = 0.0
		for slot: MarginContainer in pair:
			for child: Node in slot.get_children():
				var button: PropButton = child as PropButton
				button.stand_tall = stand
				tall = maxf(tall, button.get_combined_minimum_size().y)
		for slot: MarginContainer in pair:
			slot.custom_minimum_size = Vector2(cell, tall)


## The things' grid stands on the place's foot, however tall its rows grow.
func _stand_things() -> void:
	_things.reset_size()
	_things.position.y = size.y - _things.get_combined_minimum_size().y


## The slip's margins over and under its words at font_size: its first line's capitals and
## its last baseline prompt_gap.y inside its paper. Its sides are SlipPad's.
func _set_slip_margins(font_size: int) -> void:
	var paper: RoomBox = _slip.get_theme_stylebox("panel") as RoomBox
	var font: Font = reading.get_theme_font("font")
	var edge: Vector4 = _desk.prompt_edge
	paper.content_margin_top = edge.y + _desk.prompt_gap.y - WordBox.cap_drop(font, font_size)
	paper.content_margin_bottom = edge.w + _desk.prompt_gap.y - font.get_descent(font_size)


## The slip with its paint ending on the board's foot line and its right line: as tall as its
## prompt and as wide as its words wrapped in its lane, prompt_width, so it grows left and up.
func _place_slip() -> void:
	_wrap()
	reading.text = SumLines.lay(_said, reading)
	WordBox.narrow(reading)
	SlipPad.by_ink(_slip, reading, _desk.prompt_edge, _desk.prompt_gap.x)
	_slip.reset_size()
	_slip.size = _slip.get_combined_minimum_size()
	var paint: Rect2 = ArtSilhouette.of(_slip)
	_slip.position.y = TableDesk.foot_line() - _held.position.y - paint.end.y
	_slip.position.x = TableDesk.meet_line(paint, true) - _held.position.x


## Wraps the prompt at width, or with none at the slip's lane: its width less its margins at rest.
func _wrap(width: float = -1.0) -> void:
	var paper: RoomBox = _slip.get_theme_stylebox("panel") as RoomBox
	SlipPad.rest(paper, _desk.prompt_width, _desk.prompt_edge, _desk.prompt_gap)
	var lane: float = _desk.prompt_width - paper.get_minimum_size().x
	reading.custom_minimum_size.x = width if width >= 0.0 else lane
	reading.size.x = reading.custom_minimum_size.x


## Measures the prompt's box from every prompt the line can show, playing and bidding, at
## the prompt's Standard type and the slip's width. Call after hold().
func size_prompt(prompts: Array[String]) -> void:
	var room: float = 0.0
	for prompt: String in prompts:
		room = maxf(room, _prompt_height(prompt, TextSize.least(PROMPT_SIZE)))
	_prompt_room = room
	_fit_prompt()


## Shows text on the prompt line, tip its tooltip: at the chosen text size, or fitted
## down into the prompt's box where it would stand taller, never under Standard.
func say(text: String, tip: String = "") -> void:
	_said = text
	reading.text = text
	reading.tooltip_text = tip
	_slip.self_modulate.a = 0.0 if text.is_empty() else 1.0
	_fit_prompt()


## Stands the prompt's slip up while the player can do what it asks now, else down (SlipPad).
func show_prompt(on: bool) -> void:
	SlipPad.stand(_slip, on)


## True while the prompt's slip stands up or is coming up, for tests and the walks.
func prompt_up() -> bool:
	return SlipPad.stands(_slip)


## How tall the slip stands over the place's foot with the prompt's box in it, bidding
## or not: the room the glass beside the things must leave it.
func tallest(_bidding_now: bool) -> float:
	return _prompt_room + _slip.get_theme_stylebox("panel").get_minimum_size().y


## The prompt line's type now, for tests.
func prompt_size() -> int:
	return reading.get_theme_font_size("font_size")


## The prompt's box, for tests.
func prompt_room() -> float:
	return _prompt_room


## Where the place was stood: its left edge, width and foot, for the table and tests.
func held() -> Rect2:
	return _held


## The things' box on screen, for tests.
func things_rect() -> Rect2:
	return _things.get_global_rect()


## The slip's box on screen, for tests and the walks.
func slip_rect() -> Rect2:
	return _slip.get_global_rect()


func _fit_prompt() -> void:
	var fits: Callable = func(tried: int) -> bool:
		return _prompt_height(_said, tried) <= _prompt_room
	var font_size: int = TextSize.fit(PROMPT_SIZE, PROMPT_SIZE, fits)
	reading.add_theme_font_size_override("font_size", font_size)
	_set_slip_margins(font_size)
	if is_inside_tree():
		_place_slip()


## How tall the prompt line stands holding text at font_size, wrapped in the slip's lane;
## the box and the fit both measure here. _fit_prompt sets the type after.
func _prompt_height(text: String, font_size: int) -> float:
	var kept: Array = [reading.text, reading.custom_minimum_size.x]
	_wrap()
	reading.add_theme_font_size_override("font_size", font_size)
	reading.text = SumLines.lay(text, reading)
	var tall: float = reading.get_minimum_size().y
	reading.text = kept[0]
	_wrap(kept[1])
	return tall


## A toggle's label as wide as it stands at font_size, with the longest words it can show.
func _label_width(button: PropButton, font_size: int) -> float:
	var words: Array[String] = [button.text]
	if button == sort:
		for key: String in HandView.SORT_KEYS.values():
			words.append(tr("action.sort_by").format({"mode": tr(key)}))
	var font: Font = button.get_theme_font("font")
	var longest: float = 0.0
	for named: String in words:
		longest = maxf(
			longest, font.get_string_size(named, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
	var inset: Vector4 = RoomKit.ROOM.label_inset
	return longest + inset.x + inset.z


## Shows the sort in force on the tile: its banded face with the suits by suit, its plain
## face lettered by rank or by groups; turned, it turns over to it.
func show_sort(mode: HandView.Sort, turned: bool) -> void:
	var before: String = TileInk.face_letters(_sort_shown)
	_sort_shown = mode
	sort.inks = TileInk.draw.bind(TileInk.face_letters(mode), before)
	var part: String = RoomParts.TILE_TURNED if mode == HandView.Sort.SUIT else RoomParts.TILE
	sort.face(part, turned)
	if turned:
		sort.play(ThingMotion.Kind.TILE)


## Swaps Call and Pass in for the turn's controls while on, and hides Play on either way.
func show_bidding(on: bool) -> void:
	_bidding = on
	_opening = false
	_show()


## Sit out lies beside Pass only while it is offered.
func show_sit_out(on: bool) -> void:
	sit_out.visible = on


## The opening: Play on in the stamp's place.
func show_opening(on: bool) -> void:
	_opening = on and not _bidding
	_show()


## The dish is pulled close and shows its husks while the player sits the round out, and
## is pushed back full when the turn comes back.
func show_sitting_out(on: bool) -> void:
	sit_out.face(RoomParts.DISH_HUSKS if on else RoomParts.DISH)
	sit_out.hold(ThingMotion.Kind.DISH, on)
	sit_out.disabled = on


func _show() -> void:
	var turn: bool = not _bidding and not _opening
	for button: PropButton in [play, pass_turn, rules, sort]:
		button.visible = turn
	hint.visible = turn and HintSetting.shown()
	call_landlord.visible = _bidding
	decline.visible = _bidding
	play_on.visible = _opening
	if not turn:
		sit_out.visible = false


## The Hint shows only while the player keeps it on; the prompt takes a new text size
## at once.
func _on_setting(key: String) -> void:
	if key == HintSetting.SETTING:
		hint.visible = HintSetting.shown() and play.visible
	if key == TextSize.SETTING:
		_fit_prompt()
