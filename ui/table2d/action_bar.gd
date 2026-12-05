class_name ActionBar
extends Control
## What the player can do on their turn, as things on the desk at their right hand (ADR
## 0046), each lying over its label: the stamp on its pad is Play, the mug Pass, the seed
## dish Sit out (its husks while the player sits out), the spectacles Hint, the tile Sort
## and the booklet Rules. Bidding sets Call or Grab in the stamp's place and keeps the mug
## for Pass; the opening before the first play, where a Campaign may be used, sets Play on
## there. The selection's reading, or the bid, is on a slip on the glass beside them. The
## place is held at its foot (ADR 0034): a taller prompt grows the slip up into the empty
## glass. The prompt has a box as tall as the tallest prompt stands at its Standard type
## (rule 10): a prompt that would stand taller at a larger text size fits its type down
## into the box, never under Standard. Play, Pass and Sort act on the press and answer it
## within press_time; nothing waits on the answer.

## The toggles' type at Standard.
const TOGGLE_SIZE: int = 18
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
var _slip: PanelContainer = RoomKit.panel(
	RoomParts.STRIP, RoomShadow.Kind.STANDS, RoomKit.ROOM.label_inset
)
var _things: GridContainer = GridContainer.new()
## Each place among the things, holding the controls that take it in turn.
var _slots: Array[MarginContainer] = []
var _bidding: bool = false
var _opening: bool = false
## Where the place stands: its left edge, width and foot.
var _held: Rect2 = Rect2()
## The prompt's box: how tall the tallest prompt stands at its Standard type. Every prompt
## fits until size_prompt() measures it.
var _prompt_room: float = INF
## How many times the tile has been turned, so it shows its other face each press.
var _turns: int = 0


static func _thing(rest: String, opened: String) -> PropButton:
	return PropButton.new(rest, opened, PropButton.Opens.ON_HOVER, false, true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	reading.add_theme_font_size_override("font_size", TextSize.px(PROMPT_SIZE))
	reading.add_theme_color_override("font_color", ScreenKit.INK)
	reading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_slip.add_child(reading)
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
	for button: PropButton in [play, pass_turn, sort, call_landlord, decline]:
		# The command goes on the press, and the thing answers it at once.
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.sets_down = true
		button.open_time = _desk.press_time
	sort.pressed.connect(_turn_tile)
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
	RoomKit.set_words([button] as Array[Control], CommonsTheme.STYLE.button_size)


## Stands the place in box: its left edge, width and foot there. The things keep their
## grid under the ledger, each place as wide as half the room for them; the toggles' type
## fits that width, never under Standard. The slip grows upward from the foot.
func hold(box: Rect2) -> void:
	_held = box
	position = box.position
	size = box.size
	var room: float = box.size.x - _desk.things_from
	var cell: float = floorf((room - _desk.thing_gap.x) / 2.0)
	for button: PropButton in [hint, sort, rules]:
		var fits: Callable = func(tried: int) -> bool: return _label_width(button, tried) <= cell
		button.add_theme_font_size_override(
			"font_size", TextSize.fit(TOGGLE_SIZE, TOGGLE_SIZE, fits)
		)
	# Each row as tall as its tallest thing: the stamp's row stands taller than the rest.
	for slot: MarginContainer in _slots:
		slot.custom_minimum_size = Vector2(cell, 0.0)
	_things.position = Vector2(_desk.things_from, 0.0)
	_things.size = Vector2(room, 0.0)
	_stand_things()
	# The prompt wraps at the slip's width from the start, so it can be measured.
	var edges: float = _slip.get_theme_stylebox("panel").get_minimum_size().x
	reading.custom_minimum_size.x = _desk.prompt_width - edges
	_place_slip()


## The things' grid stands on the place's foot, however tall its rows grow.
func _stand_things() -> void:
	_things.reset_size()
	_things.position.y = size.y - _things.get_combined_minimum_size().y


## The slip at the place's foot and left edge, as tall as its prompt.
func _place_slip() -> void:
	_slip.reset_size()
	var tall: float = _slip.get_combined_minimum_size().y
	_slip.size = Vector2(_desk.prompt_width, tall)
	_slip.position = Vector2(0.0, size.y - tall)


## Measures the prompt's box from every prompt the line can show, playing and bidding, at
## the prompt's Standard type and the slip's width. Call after hold().
func size_prompt(prompts: Array[String]) -> void:
	var room: float = 0.0
	for prompt: String in prompts:
		room = maxf(room, _prompt_height(prompt, TextSize.least(PROMPT_SIZE)))
	_prompt_room = room
	_fit_prompt()


## Shows text on the prompt line, with tip as its tooltip: at the chosen text size, or
## where that would stand taller than the prompt's box, fitted down into it, never under
## Standard.
func say(text: String, tip: String = "") -> void:
	reading.text = text
	reading.tooltip_text = tip
	_slip.self_modulate.a = 0.0 if text.is_empty() else 1.0
	_fit_prompt()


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
	var text: String = reading.text
	var fits: Callable = func(tried: int) -> bool:
		return _prompt_height(text, tried) <= _prompt_room
	var font_size: int = TextSize.fit(PROMPT_SIZE, PROMPT_SIZE, fits)
	reading.add_theme_font_size_override("font_size", font_size)
	if is_inside_tree():
		_place_slip()


## How tall the prompt line stands holding text at font_size, at the slip's width. The
## box and the fit both measure here, so they cannot disagree. It leaves the line's type
## at font_size: _fit_prompt sets the type after every measurement.
func _prompt_height(text: String, font_size: int) -> float:
	var shown: String = reading.text
	reading.text = text
	reading.add_theme_font_size_override("font_size", font_size)
	var tall: float = reading.get_minimum_size().y
	reading.text = shown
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


## The tile shows its other face at each press: plain, then red-banded.
func _turn_tile() -> void:
	_turns += 1
	sort.face(RoomParts.TILE_TURNED if _turns % 2 == 1 else RoomParts.TILE)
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
