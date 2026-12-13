class_name CheatSheet
extends Control
## The Rules booklet, open on the darkened desk as a two-page spread in a red cloth cover
## (BookletPaper). Its three parts (hand types and rank order, how a round goes, what is in
## play with the wild ranks and scoring words) are named in a running head and turned to by
## it, by the page corners (PageCorner), by Left and Right and by the pad shoulders. Redraws on
## every run event while open. It rises from the booklet; a click off the book closes it.

## Colour of the darkening over the desk behind the open booklet.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.72)
## Translation keys of the three part names.
const PARTS: PackedStringArray = ["cheat.title", "rules.round.title", "cheat.active"]
## Font size of the running head, page count and corner arrows at the standard text size.
const SMALL_SIZE: int = 18
## Stage height the spread is placed for; a taller screen centres it.
const STAGE_TALL: float = 1080.0

## The rules in force this round, one line each, as the third part prints them.
var active_rules: Label = Label.new()
## Control the booklet rises from (the Rules control); set by the table.
var opens_from: Control = null
## Animates the spread out of the booklet and back.
var rise: BookletRise
var _desk: DeskTop = TableDesk.DESK
var _controller: RunController
## Each hand type's Rate, by Pattern.Type.
var _rates: Dictionary[int, Label] = {}
var _order: Label = Label.new()
## The wild ranks' rules while one is wild, else empty.
var _wild: Label = Label.new()
var _book: Control = Control.new()
## Where the open booklet lies once it has risen.
var _home: Vector2 = Vector2.ZERO
## Hidden holder for the texts the pages print from, and for the rank order while it is on
## no page.
var _spare: Control = Control.new()
var _spreads: Array[Array] = []
## Index of the spread each part starts on.
var _starts: Array[int] = []
var _shown: int = 0
var _head: RunningHead = RunningHead.new(PARTS, SMALL_SIZE)
var _turns: Array[PageCorner] = [PageCorner.new(-1), PageCorner.new(1)]
var _count: Label = Label.new()
var _close: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false, true)


func _init() -> void:
	rise = BookletRise.new(self, _book)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_book.mouse_filter = Control.MOUSE_FILTER_STOP
	_book.draw.connect(_draw_book)
	add_child(_book)
	# The parts' names sit at the head of the left page and are laid out with the pages (reflow).
	_head.chosen.connect(_turn_to_part)
	_book.add_child(_head)
	for corner: PageCorner in _turns:
		corner.pressed.connect(_turn.bind(corner.step))
		_book.add_child(corner)
	_count.add_theme_font_size_override("font_size", TextSize.px(SMALL_SIZE))
	_count.add_theme_color_override("font_color", ScreenKit.INK)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_book.add_child(_count)
	_close.text = tr("cheat.close")
	# A plate with no prop over it, like the other controls.
	_close.set_thing_tall(0.0)
	_close.foot_gap = 0.0
	_close.focus_mode = Control.FOCUS_ALL
	RoomKit.set_words([_close] as Array[Control], ActionBar.WORDS_SIZE)
	_close.pressed.connect(shut)
	# On the wood, not on the book, so it stays put while the spread comes and goes.
	add_child(_close)
	_spare.visible = false
	add_child(_spare)
	for label: Label in [active_rules, _order, _wild]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_spare.add_child(label)
	resized.connect(_place)
	visible = false


## Centres the spread on the screen, puts the corners and page count at its pages' feet and
## Close on the wood under it.
func _place() -> void:
	var spread: Rect2 = _desk.spread
	spread.position.y += (size.y - STAGE_TALL) / 2.0
	_home = spread.position
	_book.position = spread.position
	rise.set_home(_home)
	_book.size = spread.size
	_book.pivot_offset = spread.size / 2.0
	var foot: float = spread.size.y - _desk.page_margin.w / 2.0
	var close_size: Vector2 = _close.get_combined_minimum_size()
	close_size.x = maxf(close_size.x, _desk.page_corner * 2.0)
	_close.size = close_size
	var close_y: float = spread.size.y + _desk.cover + _desk.close_gap
	_close.position = _home + Vector2((spread.size.x - _close.size.x) / 2.0, close_y)
	var count_tall: float = _count.get_combined_minimum_size().y
	_count.size = Vector2(spread.size.x / 2.0, count_tall)
	_count.position = Vector2(0.0, foot - count_tall / 2.0)
	var corner_size: float = _desk.page_corner
	_turns[0].position = Vector2(0.0, spread.size.y - corner_size)
	_turns[1].position = Vector2(spread.size.x - corner_size, spread.size.y - corner_size)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed:
		shut()
		accept_event()


func _input(event: InputEvent) -> void:
	if not visible or rise.closing or event.is_echo() or not event.is_pressed():
		return
	var step: int = 0
	var joypad_event: InputEventJoypadButton = event as InputEventJoypadButton
	if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_page_down"):
		step = 1
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_page_up"):
		step = -1
	elif joypad_event != null and joypad_event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		step = 1
	elif joypad_event != null and joypad_event.button_index == JOY_BUTTON_LEFT_SHOULDER:
		step = -1
	if step != 0:
		_turn(step)
		get_viewport().set_input_as_handled()


## Opens the booklet or closes it. The first call stores `controller`, whose events redraw an
## open booklet. Opens on the first spread, rising from the Rules control.
func toggle(controller: RunController) -> void:
	if _controller == null:
		_controller = controller
		_controller.event_emitted.connect(func(_event: RunEvent) -> void: refresh())
	if visible and not rise.closing:
		shut()
		return
	rise.closing = false
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	visible = true
	move_to_front()
	_shown = 0
	refresh()
	rise.open(opens_from)


## Closes the booklet: the spread runs back into the booklet and hides, at once under reduced
## motion. Clicks reach the desk from the first frame.
func shut() -> void:
	if not visible or rise.closing:
		return
	rise.closing = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	rise.close(opens_from, hide)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		rise.closing = false
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		rise.stop()
		rise.at(1.0)


## Redraws the booklet from the run as it stands now; does nothing while it is closed.
func refresh() -> void:
	if not visible or _controller == null:
		return
	active_rules.text = "\n".join(_active())
	var rank_map: PackedByteArray = _controller.table.player_table().rank_map
	_order.text = tr("cheat.order").format({"order": RulesPages.order_line(rank_map)})
	_show_wild()
	reflow()


## Lays the three parts onto spreads again from what they print now (BookletFlow), staying on
## the open spread where it still exists.
func reflow() -> void:
	if _order.get_parent() != null:
		_order.get_parent().remove_child(_order)
	for spread: Array in _spreads:
		for page: Control in spread:
			page.queue_free()
	var flow: BookletFlow = BookletFlow.new(_book)
	_head.position = Vector2(_desk.page_margin.x, _desk.page_margin.y)
	flow.left_top = _head.lay(flow.measure()) + _desk.paragraph
	var printer: RulesPages = RulesPages.new(flow.measure())
	var rules: RuleSet = _controller.table.player_table().rules
	_rates.clear()
	flow.lay_part([printer.types(_rate_text, _rates), printer.ranks(_order, rules)], false)
	flow.lay_part([printer.round_lines(rules)], true)
	var active: PackedStringArray = active_rules.text.split("\n")
	flow.lay_part([printer.in_play(active, _wild), printer.scoring()], false)
	_spreads = flow.spreads
	_starts = flow.starts
	turn_to(clampi(_shown, 0, _spreads.size() - 1))


func _turn(step: int) -> void:
	turn_to(clampi(_shown + step, 0, _spreads.size() - 1))


## Opens the booklet at the first spread of `part`: 0 the hand types, 1 how a round goes,
## 2 what is in play.
func show_part(part: int) -> void:
	_turn_to_part(part)


func _turn_to_part(part: int) -> void:
	turn_to(_starts[part])


## Opens the booklet at `spread`, counted from 0.
func turn_to(spread: int) -> void:
	_shown = spread
	for index: int in _spreads.size():
		for page: Control in _spreads[index]:
			page.visible = index == spread
	var part: int = 0
	while part + 1 < _starts.size() and spread >= _starts[part + 1]:
		part += 1
	_head.open(part)
	_turns[0].disabled = spread == 0
	_turns[1].disabled = spread == _spreads.size() - 1
	_count.text = tr("rules.page").format({"page": spread + 1, "pages": _spreads.size()})


func _draw_book() -> void:
	BookletPaper.draw(_book, _book.size)


## Every rule in force now: the Cadres', the boss's for the Set and the player's seat's under
## a Reform such as Industrialization.
func _active() -> PackedStringArray:
	var active: PackedStringArray = []
	var texts: RunTexts = _controller.texts
	for id: String in _controller.items.active_modifier_ids():
		active.append("%s: %s" % [texts.modifier_name(id), texts.modifier_text(id)])
	var boss: String = _controller.items.boss()
	if not boss.is_empty():
		active.append("%s: %s" % [texts.modifier_name(boss), texts.modifier_text(boss)])
	for reform_id: String in _controller.items.table_rule_reforms():
		active.append("%s: %s" % [texts.reform_name(reform_id), texts.reform_text(reform_id)])
	if active.is_empty():
		active.append(tr("cheat.none"))
	return active


## Sets the wild ranks' text while a rank is wild: which ranks and what the player's wild
## cards may stand in for, the bomb order and where Grain comes from.
func _show_wild() -> void:
	var ranks: Array[int] = _controller.table.wild_ranks()
	if ranks.is_empty():
		_wild.text = ""
		return
	var is_big_bombs: bool = _controller.table.big_bombs()
	var order_key: String = "cheat.wild.order.big" if is_big_bombs else "cheat.wild.order"
	var lines: PackedStringArray = [
		"%s. %s" % [ReadingText.wild_line(ranks), tr("cheat.wild.stand_in")],
		"%s %s" % [tr(order_key), tr("cheat.wild.grain")],
	]
	_wild.text = "\n".join(lines)


## The open booklet's screen rect at its resting position, for tests.
func sheet_rect() -> Rect2:
	return Rect2(global_position + _home, _book.size)


## Empty space at the foot of the open spread's right page, in screen coordinates at the
## booklet's resting position: below its text by a paragraph gap, above its page corner, and as
## wide as the page. Zero height while the page is full. Wang's slip sits here while open.
func free_foot() -> Rect2:
	var spread: Array[Control] = pages()
	if spread.size() < 2:
		return Rect2()
	var page: Control = spread[1]
	var page_origin: Vector2 = global_position + _home + page.position
	var top: float = page_origin.y + page.get_combined_minimum_size().y + _desk.paragraph
	var bottom: float = maxf(_desk.page_margin.w, _desk.page_corner)
	var foot: float = global_position.y + _home.y + _book.size.y - bottom
	return Rect2(page_origin.x, top, page.size.x, maxf(foot - top, 0.0))


## Number of spreads in the booklet, for tests.
func spreads() -> int:
	return _spreads.size()


## The spread open now, counted from 0, for tests.
func shown() -> int:
	return _shown


## The pages of the spread open now, for tests.
func pages() -> Array[Control]:
	var visible_pages: Array[Control] = []
	if not _spreads.is_empty():
		visible_pages.assign(_spreads[_shown])
	return visible_pages


## The wild ranks' section as shown, or empty while it is hidden, for tests.
func wild_text() -> String:
	return _wild.text


## A hand type's Rate at the run's level, with the level when it is above 1. `type` is a
## Pattern.Type value.
func _rate_text(type: int) -> String:
	var level: int = _controller.figures.hand_level(type)
	var rate: int = _controller.figures.hand_rate(type, level)
	if level > 1:
		return tr("cheat.rate.level").format({"rate": rate, "level": level})
	return tr("cheat.rate").format({"rate": rate})


## The Rate text shown for hand type `type` (a Pattern.Type value), for tests.
func rate_text(type: int) -> String:
	return _rates[type].text


## The running head over the left page, for tests.
func running_head() -> RunningHead:
	return _head


## The Close button, which the tutorial points at.
func close_button() -> Button:
	return _close


## The page-turn corners, back then forward, for tests.
func corners() -> Array[PageCorner]:
	return _turns


## The rank order line as shown, for tests.
func rank_order_text() -> String:
	return _order.text


## The rules in force as shown, for tests.
func active_text() -> String:
	return active_rules.text
