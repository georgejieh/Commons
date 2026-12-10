class_name CheatSheet
extends Control
## The Rules booklet (ADR 0046), open on the darkened desk as a two-page spread in a red
## cloth cover (BookletPaper), its index tabs down the right page's fore-edge. Its tabs are
## its three parts, each a spread using both pages: the hand types with a small example of
## each and its Rate at the run's level for it, naming the level once a Directive has
## raised it, facing the rank order and the ranks, chains, Bomb and Rocket; how a round
## goes, across both pages broken at a paragraph; and what is in play now, with the wild
## ranks while one is wild (ADR 0029), facing the scoring words. The pages turn by the
## tabs, by the turned-up corners at the pages' feet (PageCorner), by Left and Right and by
## the pad's shoulders; the page count stands at the left page's foot and Close is a plate
## on the wood under the book. While open it redraws on every run event, so a changed rule
## shows the frame it changes. A part longer than its spread runs onto another spread,
## never drawn smaller (ADR 0034). It comes up from the booklet among the controls; a
## click off it closes it.

## How dark the desk goes behind the open booklet.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.72)
## The three parts, by their tabs' words.
const PARTS: PackedStringArray = ["cheat.title", "rules.round.title", "cheat.active"]
## The type of the tabs and the page count, at Standard.
const TAB_SIZE: int = 18
## The stage's height the spread is placed for; a taller screen centres it.
const STAGE_TALL: float = 1080.0

## The rules in force this round, a line each, as the third part prints them.
var active_rules: Label = Label.new()
## Where the booklet comes up from: the Rules control, once the table has said.
var opens_from: Control = null
## The spread's way out of the booklet and back.
var rise: BookletRise
var _desk: DeskTop = TableDesk.DESK
var _controller: RunController
## Each hand type's Rate, by Pattern.Type.
var _rates: Dictionary[int, Label] = {}
var _order: Label = Label.new()
## The wild ranks' rules while one is wild (ADR 0029), else empty.
var _wild: Label = Label.new()
var _book: Control = Control.new()
## Where the open booklet lies once it has come up.
var _home: Vector2 = Vector2.ZERO
## Holds, unseen, the text the pages print from and the rank order while it is on no page.
var _spare: Control = Control.new()
var _spreads: Array[Array] = []
## The spread each part starts on.
var _starts: Array[int] = []
var _shown: int = 0
var _tabs: Array[Button] = []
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
	# The tabs stand down the right page's fore-edge (IndexTab), laid with the spread.
	for index: int in PARTS.size():
		var tab: Button = _small_button(tr(PARTS[index]))
		tab.toggle_mode = true
		tab.pressed.connect(_turn_to_part.bind(index))
		IndexTab.dress(tab)
		for changed: Signal in [tab.mouse_entered, tab.mouse_exited]:
			changed.connect(_book.queue_redraw)
		_book.add_child(tab)
		_tabs.append(tab)
	for corner: PageCorner in _turns:
		corner.pressed.connect(_turn.bind(corner.step))
		_book.add_child(corner)
	_count.add_theme_font_size_override("font_size", TextSize.px(TAB_SIZE))
	_count.add_theme_color_override("font_color", ScreenKit.INK)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_book.add_child(_count)
	_close.text = tr("cheat.close")
	# A plate with no thing over it, like the controls' own.
	_close.set_thing_tall(0.0)
	_close.foot_gap = 0.0
	_close.focus_mode = Control.FOCUS_ALL
	RoomKit.set_words([_close] as Array[Control], ActionBar.WORDS_SIZE)
	_close.pressed.connect(shut)
	# On the wood, not on the book: it stays where it lies while the spread comes and goes.
	add_child(_close)
	_spare.visible = false
	add_child(_spare)
	for label: Label in [active_rules, _order, _wild]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_spare.add_child(label)
	resized.connect(_place)
	visible = false


func _small_button(words: String) -> Button:
	var made: Button = Button.new()
	made.text = words
	made.theme_type_variation = CommonsTheme.GHOST
	made.add_theme_font_size_override("font_size", TextSize.px(TAB_SIZE))
	made.focus_mode = Control.FOCUS_NONE
	return made


## The spread centred on the screen, its tabs down its right edge, its corners and the
## page count at its pages' feet, and Close on the wood under it.
func _place() -> void:
	var spread: Rect2 = _desk.spread
	spread.position.y += (size.y - STAGE_TALL) / 2.0
	# The tabs' ends keep the margin the book keeps over its cover; where the room right of
	# the book is short of it, the book moves left, staying whole.
	var reach: float = IndexTab.lay(_tabs, spread.size.x)
	var margin: float = _desk.spread.position.y - _desk.cover
	var over: float = spread.end.x + reach - (size.x - margin)
	spread.position.x -= clampf(over, 0.0, maxf(spread.position.x - _desk.cover, 0.0))
	_home = spread.position
	_book.position = spread.position
	rise.set_home(_home, reach)
	_book.size = spread.size
	_book.pivot_offset = spread.size / 2.0
	var foot: float = spread.size.y - _desk.page_margin.w / 2.0
	var close_size: Vector2 = _close.get_combined_minimum_size()
	close_size.x = maxf(close_size.x, _desk.page_corner * 2.0)
	_close.size = close_size
	var under: float = spread.size.y + _desk.cover + _desk.close_gap
	_close.position = _home + Vector2((spread.size.x - _close.size.x) / 2.0, under)
	var count_tall: float = _count.get_combined_minimum_size().y
	_count.size = Vector2(spread.size.x / 2.0, count_tall)
	_count.position = Vector2(0.0, foot - count_tall / 2.0)
	var side: float = _desk.page_corner
	_turns[0].position = Vector2(0.0, spread.size.y - side)
	_turns[1].position = Vector2(spread.size.x - side, spread.size.y - side)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed:
		shut()
		accept_event()


func _input(event: InputEvent) -> void:
	if not visible or rise.closing or event.is_echo() or not event.is_pressed():
		return
	var step: int = 0
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_page_down"):
		step = 1
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_page_up"):
		step = -1
	elif pad != null and pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		step = 1
	elif pad != null and pad.button_index == JOY_BUTTON_LEFT_SHOULDER:
		step = -1
	if step != 0:
		_turn(step)
		get_viewport().set_input_as_handled()


## Opens the booklet or closes it. The first call keeps controller, whose events redraw an
## open booklet. It opens on its first spread, come up from the Rules control.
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


## Closes the booklet: the spread runs back into the booklet among the controls and goes,
## at once under reduced motion. The desk takes clicks again from the first frame.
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


## Lays the three parts onto spreads again from what they print now (BookletFlow): the
## hand types facing the rank order and the ranks, chains, Bomb and Rocket; how a round
## goes across both pages; what is in play facing the scoring words.
func reflow() -> void:
	if _order.get_parent() != null:
		_order.get_parent().remove_child(_order)
	for spread: Array in _spreads:
		for page: Control in spread:
			page.queue_free()
	var flow: BookletFlow = BookletFlow.new(_book)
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


## Opens the booklet at the first spread of a part: 0 the hand types, 1 how a round goes,
## 2 what is in play.
func show_part(part: int) -> void:
	_turn_to_part(part)


func _turn_to_part(part: int) -> void:
	turn_to(_starts[part])


## Opens the booklet at a spread, counted from 0.
func turn_to(spread: int) -> void:
	_shown = spread
	for index: int in _spreads.size():
		for page: Control in _spreads[index]:
			page.visible = index == spread
	for part: int in _tabs.size():
		var last: int = _starts[part + 1] - 1 if part + 1 < _starts.size() else _spreads.size() - 1
		_tabs[part].set_pressed_no_signal(spread >= _starts[part] and spread <= last)
	_book.queue_redraw()
	_turns[0].disabled = spread == 0
	_turns[1].disabled = spread == _spreads.size() - 1
	_count.text = tr("rules.page").format({"page": spread + 1, "pages": _spreads.size()})


func _draw_book() -> void:
	BookletPaper.draw(_book, _book.size, _tabs, _open_part())


## The part whose tab lies open, for the spread shown.
func _open_part() -> int:
	for part: int in _tabs.size():
		if _tabs[part].button_pressed:
			return part
	return -1


## Every rule in force now: the Cadres', the boss's for the Set (ADR 0043) and the player's
## seat's under a Reform such as Industrialization.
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


## The wild ranks' rules, while one is in force: which ranks, what the player's wild cards
## may stand in for and that a villager's are plain (ADR 0039), the bomb order, by size
## first under bigger bombs, and where Grain comes from.
func _show_wild() -> void:
	var ranks: Array[int] = _controller.table.wild_ranks()
	if ranks.is_empty():
		_wild.text = ""
		return
	var big: bool = _controller.table.big_bombs()
	var order: String = "cheat.wild.order.big" if big else "cheat.wild.order"
	var lines: PackedStringArray = [
		"%s. %s" % [ReadingText.wild_line(ranks), tr("cheat.wild.stand_in")],
		"%s %s" % [tr(order), tr("cheat.wild.grain")],
	]
	_wild.text = "\n".join(lines)


## The open booklet's box on screen where it comes to lie, for tests.
func sheet_rect() -> Rect2:
	return Rect2(global_position + _home, _book.size)


## The empty foot of the open spread's right page on screen where the booklet comes to lie:
## under its words by a paragraph's gap and over its turned-up corner, as wide as its
## words. Empty while the page is full. Wang's slip stands there while the booklet is open.
func free_foot() -> Rect2:
	var spread: Array[Control] = pages()
	if spread.size() < 2:
		return Rect2()
	var page: Control = spread[1]
	var at: Vector2 = global_position + _home + page.position
	var top: float = at.y + page.get_combined_minimum_size().y + _desk.paragraph
	var bottom: float = maxf(_desk.page_margin.w, _desk.page_corner)
	var foot: float = global_position.y + _home.y + _book.size.y - bottom
	return Rect2(at.x, top, page.size.x, maxf(foot - top, 0.0))


## How many spreads the booklet has, and the one open, for tests.
func spreads() -> int:
	return _spreads.size()


## The spread open now, counted from 0, for tests.
func shown() -> int:
	return _shown


## The pages of the spread open now, for tests.
func pages() -> Array[Control]:
	var made: Array[Control] = []
	if not _spreads.is_empty():
		made.assign(_spreads[_shown])
	return made


## The wild ranks' section as shown, or empty while it is hidden, for tests.
func wild_text() -> String:
	return _wild.text


## A hand type's Rate at the run's level for it, with the level once it is above the
## first. type is a Pattern.Type value.
func _rate_text(type: int) -> String:
	var level: int = _controller.figures.hand_level(type)
	var rate: int = _controller.figures.hand_rate(type, level)
	if level > 1:
		return tr("cheat.rate.level").format({"rate": rate, "level": level})
	return tr("cheat.rate").format({"rate": rate})


## The Rate shown for a hand type, a Pattern.Type value, for tests.
func rate_text(type: int) -> String:
	return _rates[type].text


## The index tabs, in the parts' order, for tests.
func tabs() -> Array[Button]:
	return _tabs


## The Close button, which the arrival points at (ADR 0026).
func close_button() -> Button:
	return _close


## The page turners, back and on, for tests.
func corners() -> Array[PageCorner]:
	return _turns


## The rank order line as shown, for tests.
func rank_order_text() -> String:
	return _order.text


## The rules in force as shown, for tests.
func active_text() -> String:
	return active_rules.text
