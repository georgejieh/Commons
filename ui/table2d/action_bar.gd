class_name ActionBar
extends Control
## Controls for the player's turn, drawn as props on the desk at the player's right hand. The
## stamp is Play (Call or Grab while bidding, Play on in the opening), the mug is Pass, the seed
## dish is Sit out, the spectacles are Hint, the tile is Sort and the booklet is Rules.
## A slip on the glass beside them shows the selection's reading or the bid. The slip's foot is
## fixed, so a taller prompt grows upward. Play, Pass and Sort act on the press, not the release.

## Font size of every label at the standard text size.
const WORDS_SIZE: int = 22
## Fraction of the ink a refused command's label keeps; keeps 4.5:1 contrast on the paper.
const REFUSED_INK: float = 0.72
## Font size of the prompt at the standard text size.
const PROMPT_SIZE: int = 24

## Prompt line on the slip: the selection's reading and projected score, or the bid.
var reading: Label = Label.new()
## Plays the selected cards (the stamp).
var play: PropButton = ActionBar._thing(RoomParts.STAMP, RoomParts.STAMP_LIFTED)
## Passes the turn (the mug).
var pass_turn: PropButton = ActionBar._thing(RoomParts.MUG, RoomParts.MUG_TIPPED)
## Sits the round out when nothing held can answer the trick (the seed dish); hidden unless
## offered.
var sit_out: PropButton = ActionBar._thing(RoomParts.DISH, RoomParts.DISH)
## Toggles the hint (the spectacles); shown only while the hint setting is on.
var hint: PropButton = ActionBar._thing(RoomParts.SPECTACLES, RoomParts.SPECTACLES_OPEN)
## Cycles the hand's sort order (the tile); its label names the mode.
var sort: PropButton = ActionBar._thing(RoomParts.TILE, RoomParts.TILE)
## Opens the Rules booklet.
var rules: PropButton = ActionBar._thing(RoomParts.RULE_BOOK, RoomParts.RULE_BOOK_OPEN)
## Calls the landlord or grabs the seat (the stamp), while bidding.
var call_landlord: PropButton = ActionBar._thing(RoomParts.STAMP, RoomParts.STAMP_LIFTED)
## Declines to call the landlord (the mug), while bidding.
var decline: PropButton = ActionBar._thing(RoomParts.MUG, RoomParts.MUG_TIPPED)
## Plays on from the opening before the first play (the stamp).
var play_on: PropButton = ActionBar._thing(RoomParts.STAMP, RoomParts.STAMP_LIFTED)

var _desk: DeskTop = TableDesk.DESK
var _slip: PanelContainer = RoomKit.panel(RoomParts.STRIP, RoomShadow.Kind.STANDS, Vector4.ZERO)
var _things: GridContainer = GridContainer.new()
## One slot per grid cell, holding the controls that can occupy it.
var _slots: Array[MarginContainer] = []
var _bidding: bool = false
var _opening: bool = false
## The box given to hold(): left edge, width and bottom.
var _held: Rect2 = Rect2()
## Height of the tallest prompt at the standard text size; INF until size_prompt().
var _prompt_room: float = INF
var _said: String = ""
## The sort order the tile currently shows.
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
		# The command fires on the press and the prop answers at once.
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.sets_down = true
		button.open_time = _desk.press_time
	# Each prop plays its own motion alongside the command.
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


## Every control, in slot order.
func _all() -> Array[PropButton]:
	var buttons: Array[PropButton] = []
	for slot: MarginContainer in _slots:
		for child: Node in slot.get_children():
			buttons.append(child as PropButton)
	return buttons


## A control that is not refused glows while it has focus, or while the hand is over it and
## no other control here has focus.
func _lit(button: PropButton) -> bool:
	if button.has_focus():
		return true
	var holder: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return button.is_touched() and not (holder is PropButton and holder in _all())


func _relight() -> void:
	for button: PropButton in _all():
		button.glow().queue_redraw()


## Lays out the bar inside `box`. The grid keeps two columns, each as wide as half the room
## left of `things_from`; the labels' shared font size shrinks to fit, never below the
## standard size. The slip grows upward from the bottom edge.
func hold(box: Rect2) -> void:
	_held = box
	position = box.position
	size = box.size
	var room: float = box.size.x - _desk.things_from
	var cell: float = TableDesk.control_cell(box)
	var fits: Callable = func(candidate_size: int) -> bool:
		for button: PropButton in _all():
			if _label_width(button, candidate_size) > cell:
				return false
		return true
	var label_font_size: int = TextSize.fit(WORDS_SIZE, WORDS_SIZE, fits)
	for button: PropButton in _all():
		button.add_theme_font_size_override("font_size", label_font_size)
	_stand_rows(cell)
	_things.position = Vector2(_desk.things_from, 0.0)
	_things.size = Vector2(room, 0.0)
	_stand_things()
	_place_slip()


## Sets each row to the height of its tallest prop, shown or not, so rows do not resize when
## the dish or spectacles are hidden.
func _stand_rows(cell: float) -> void:
	for first_slot: int in range(0, _slots.size(), 2):
		var pair: Array[MarginContainer] = [_slots[first_slot], _slots[first_slot + 1]]
		var row_height: float = 0.0
		for slot: MarginContainer in pair:
			for child: Node in slot.get_children():
				row_height = maxf(row_height, (child as PropButton).thing_tall())
		var tall: float = 0.0
		for slot: MarginContainer in pair:
			for child: Node in slot.get_children():
				var button: PropButton = child as PropButton
				button.stand_tall = row_height
				tall = maxf(tall, button.get_combined_minimum_size().y)
		for slot: MarginContainer in pair:
			slot.custom_minimum_size = Vector2(cell, tall)


## Anchors the grid's bottom to the bar's bottom, however tall the rows grow.
func _stand_things() -> void:
	_things.reset_size()
	_things.position.y = size.y - _things.get_combined_minimum_size().y


## Sets the slip's vertical margins for `font_size`: the first line's capitals and the last
## baseline sit `prompt_gap.y` inside the paper. Horizontal margins come from SlipPad.
func _set_slip_margins(font_size: int) -> void:
	var paper: RoomBox = _slip.get_theme_stylebox("panel") as RoomBox
	var font: Font = reading.get_theme_font("font")
	var edge: Vector4 = _desk.prompt_edge
	paper.content_margin_top = edge.y + _desk.prompt_gap.y - WordBox.cap_drop(font, font_size)
	paper.content_margin_bottom = edge.w + _desk.prompt_gap.y - font.get_descent(font_size)


## Sizes the slip to its wrapped prompt and places it so its painted edge meets the board's
## foot line and right line; it grows left and up.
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


## Wraps the prompt at `width`, or at the slip's lane (prompt_width less margins) if negative.
func _wrap(width: float = -1.0) -> void:
	var paper: RoomBox = _slip.get_theme_stylebox("panel") as RoomBox
	SlipPad.rest(paper, _desk.prompt_width, _desk.prompt_edge, _desk.prompt_gap)
	var lane: float = _desk.prompt_width - paper.get_minimum_size().x
	reading.custom_minimum_size.x = width if width >= 0.0 else lane
	reading.size.x = reading.custom_minimum_size.x


## Measures the tallest prompt among `prompts` at the standard text size and slip width.
## Call after hold().
func size_prompt(prompts: Array[String]) -> void:
	var room: float = 0.0
	for prompt: String in prompts:
		room = maxf(room, _prompt_height(prompt, TextSize.least(PROMPT_SIZE)))
	_prompt_room = room
	_fit_prompt()


## Shows `text` on the prompt line with `tip` as its tooltip. The font size shrinks to keep
## the prompt inside its measured box, never below the standard size.
func say(text: String, tip: String = "") -> void:
	_said = text
	reading.text = text
	reading.tooltip_text = tip
	_slip.self_modulate.a = 0.0 if text.is_empty() else 1.0
	_fit_prompt()


## Raises the slip while the player can act on the prompt, else lowers it (SlipPad).
func show_prompt(on: bool) -> void:
	SlipPad.stand(_slip, on)


## True while the slip is up or rising, for tests and the walks.
func prompt_up() -> bool:
	return SlipPad.stands(_slip)


## Height of the slip above the bar's bottom, with the prompt box inside it; the glass beside
## the props must leave this much room.
func tallest(_bidding_now: bool) -> float:
	return _prompt_room + _slip.get_theme_stylebox("panel").get_minimum_size().y


## Current font size of the prompt line, for tests.
func prompt_size() -> int:
	return reading.get_theme_font_size("font_size")


## The measured prompt box height, for tests.
func prompt_room() -> float:
	return _prompt_room


## The box passed to hold(), for the table and tests.
func held() -> Rect2:
	return _held


## The props' grid rect in screen coordinates, for tests.
func things_rect() -> Rect2:
	return _things.get_global_rect()


## The slip's rect in screen coordinates, for tests and the walks.
func slip_rect() -> Rect2:
	return _slip.get_global_rect()


func _fit_prompt() -> void:
	var fits: Callable = func(candidate_size: int) -> bool:
		return _prompt_height(_said, candidate_size) <= _prompt_room
	var font_size: int = TextSize.fit(PROMPT_SIZE, PROMPT_SIZE, fits)
	reading.add_theme_font_size_override("font_size", font_size)
	_set_slip_margins(font_size)
	if is_inside_tree():
		_place_slip()


## Height of the prompt line holding `text` at `font_size`, wrapped in the slip's lane. Used
## to measure the box and to fit the font size.
func _prompt_height(text: String, font_size: int) -> float:
	var saved: Array = [reading.text, reading.custom_minimum_size.x]
	_wrap()
	reading.add_theme_font_size_override("font_size", font_size)
	reading.text = SumLines.lay(text, reading)
	var tall: float = reading.get_minimum_size().y
	reading.text = saved[0]
	_wrap(saved[1])
	return tall


## Width of a button's label at `font_size`, using the longest text it can show.
func _label_width(button: PropButton, font_size: int) -> float:
	var texts: Array[String] = [button.text]
	if button == sort:
		for key: String in HandView.SORT_KEYS.values():
			texts.append(tr("action.sort_by").format({"mode": tr(key)}))
	var font: Font = button.get_theme_font("font")
	var longest: float = 0.0
	for label_text: String in texts:
		longest = maxf(
			longest, font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
	var inset: Vector4 = RoomKit.ROOM.label_inset
	return longest + inset.x + inset.z


## Shows `mode` on the tile: the suit mode uses the banded face, the others a plain face with
## rank or group letters. When `turned`, the tile flips to it.
func show_sort(mode: HandView.Sort, turned: bool) -> void:
	var previous_letters: String = TileInk.face_letters(_sort_shown)
	_sort_shown = mode
	sort.inks = TileInk.draw.bind(TileInk.face_letters(mode), previous_letters)
	var face_part: String = RoomParts.TILE_TURNED if mode == HandView.Sort.SUIT else RoomParts.TILE
	sort.face(face_part, turned)
	if turned:
		sort.play(ThingMotion.Kind.TILE)


## Swaps Call and Pass in for the turn's controls while `on`; Play is hidden either way.
func show_bidding(on: bool) -> void:
	_bidding = on
	_opening = false
	_show()


## Shows Sit out beside Pass only while it is offered.
func show_sit_out(on: bool) -> void:
	sit_out.visible = on


## Shows Play on in the stamp's place (the opening).
func show_opening(on: bool) -> void:
	_opening = on and not _bidding
	_show()


## Pulls the dish close and shows its husks while the player sits the round out, and puts it
## back when the turn returns.
func show_sitting_out(on: bool) -> void:
	sit_out.face(RoomParts.DISH_HUSKS if on else RoomParts.DISH)
	sit_out.hold(ThingMotion.Kind.DISH, on)
	sit_out.disabled = on


func _show() -> void:
	var is_turn: bool = not _bidding and not _opening
	for button: PropButton in [play, pass_turn, rules, sort]:
		button.visible = is_turn
	hint.visible = is_turn and HintSetting.shown()
	call_landlord.visible = _bidding
	decline.visible = _bidding
	play_on.visible = _opening
	if not is_turn:
		sit_out.visible = false


## The Hint follows its setting; the prompt refits when the text size changes.
func _on_setting(key: String) -> void:
	if key == HintSetting.SETTING:
		hint.visible = HintSetting.shown() and play.visible
	if key == TextSize.SETTING:
		_fit_prompt()
