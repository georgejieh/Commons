class_name CheatSheet
extends Control
## The Rules booklet (ADR 0046), open on the darkened desk as a two-page spread with its
## spine down the middle. Its tabs are its three parts: the hand types with a small example
## of each and its Rate at the run's level for it, naming the level once a Directive has
## raised it, and the rank order; how a round goes; and what is in play now, with the wild
## ranks while one is wild (ADR 0029) and the scoring words. The pages turn by the tabs, by
## the turned-up corners, by Left and Right and by the pad's shoulders. While open it
## redraws on every run event, so a changed rule shows the frame it changes. A part longer
## than its spread runs onto another spread, never drawn smaller (ADR 0034). It comes up
## from the booklet among the controls; a click off it closes it.

## How dark the desk goes behind the open booklet.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.72)
## The three parts, by their tabs' words.
const PARTS: PackedStringArray = ["cheat.title", "rules.round.title", "cheat.active"]
## The type of the tabs and the page count, at Standard.
const TAB_SIZE: int = 18
## The stage's height the spread is placed for; a taller screen centres it.
const STAGE_TALL: float = 1080.0
## Where the booklet keeps the tween that brings it up.
const RISE_META: StringName = &"cheat_sheet_rise"

## The rules in force this round, a line each, as the third part prints them.
var active_rules: Label = Label.new()
## Where the booklet comes up from: the Rules control, once the table has said.
var opens_from: Control = null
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
var _turns: Array[Button] = []
var _count: Label = Label.new()
var _close: Button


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
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.position = Vector2(_desk.page_margin.x, 0.0)
	tabs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for index: int in PARTS.size():
		var tab: Button = _small_button(tr(PARTS[index]))
		tab.toggle_mode = true
		tab.pressed.connect(_turn_to_part.bind(index))
		tabs.add_child(tab)
		_tabs.append(tab)
	_book.add_child(tabs)
	tabs.resized.connect(func() -> void: tabs.position.y = -tabs.size.y)
	for step: int in [-1, 1]:
		var corner: Button = _small_button("<" if step < 0 else ">")
		corner.tooltip_text = tr("rules.turn_tip")
		corner.pressed.connect(_turn.bind(step))
		_book.add_child(corner)
		_turns.append(corner)
	_count.add_theme_font_size_override("font_size", TextSize.px(TAB_SIZE))
	_count.add_theme_color_override("font_color", ScreenKit.INK)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_book.add_child(_count)
	_close = ScreenKit.button(tr("cheat.close"), CommonsTheme.PRIMARY)
	_close.pressed.connect(func() -> void: visible = false)
	_book.add_child(_close)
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


## The spread centred on the screen, its tabs over it and its corners and Close at its foot.
func _place() -> void:
	var spread: Rect2 = _desk.spread
	spread.position.y += (size.y - STAGE_TALL) / 2.0
	_home = spread.position
	_book.position = spread.position
	_book.size = spread.size
	_book.pivot_offset = spread.size / 2.0
	var foot: float = spread.size.y - _desk.page_margin.w / 2.0
	var close_size: Vector2 = _close.get_combined_minimum_size()
	_close.size = close_size
	_close.position = Vector2((spread.size.x - close_size.x) / 2.0, foot - close_size.y / 2.0)
	_count.size = Vector2(spread.size.x / 2.0 - _desk.page_margin.z, close_size.y)
	_count.position = Vector2(0.0, foot - close_size.y / 2.0)
	for index: int in _turns.size():
		var corner: Button = _turns[index]
		corner.size = corner.get_combined_minimum_size()
		var x: float = _desk.page_margin.x if index == 0 else spread.size.x - _desk.page_margin.x
		corner.position = Vector2(x - corner.size.x * index, foot - corner.size.y / 2.0)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed:
		visible = false
		accept_event()


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo() or not event.is_pressed():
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
	visible = not visible
	if visible:
		move_to_front()
		_shown = 0
		refresh()
		_rise()


## Redraws the booklet from the run as it stands now; does nothing while it is closed.
func refresh() -> void:
	if not visible or _controller == null:
		return
	active_rules.text = "\n".join(_active())
	var rank_map: PackedByteArray = _controller.table.player_table().rank_map
	_order.text = tr("cheat.order").format({"order": " < ".join(RulesPages.rank_order(rank_map))})
	_show_wild()
	reflow()


## Lays the three parts onto spreads again from what they print now, each part from the
## left page of a spread of its own, a block running onto the next page where the one it
## is on is full.
func reflow() -> void:
	if _order.get_parent() != null:
		_order.get_parent().remove_child(_order)
	for spread: Array in _spreads:
		for page: Control in spread:
			page.queue_free()
	_spreads.clear()
	_starts.clear()
	var printer: RulesPages = RulesPages.new(_measure())
	_rates.clear()
	var parts: Array[Array] = [
		printer.types(_rate_text, _rates, _order),
		printer.round_lines(_controller.table.player_table().rules),
		printer.in_play(active_rules.text.split("\n"), _wild),
	]
	for part: Array in parts:
		_starts.append(_spreads.size())
		_lay_part(part)
	turn_to(clampi(_shown, 0, _spreads.size() - 1))


func _lay_part(blocks: Array) -> void:
	var room: float = _book.size.y - _desk.page_margin.y - _desk.page_margin.w
	var page: VBoxContainer = _new_page(true)
	for block: Control in blocks:
		page.add_child(block)
		var tall: float = page.get_combined_minimum_size().y
		if tall > room and page.get_child_count() > 1:
			page.remove_child(block)
			page = _new_page()
			page.add_child(block)


## The next page: the right of the spread being laid, or the left of a new one, always
## a new one for a part's first page.
func _new_page(fresh: bool = false) -> VBoxContainer:
	var last: Array = [] if _spreads.is_empty() else _spreads.back()
	if fresh or _spreads.is_empty() or last.size() == 2:
		last = []
		_spreads.append(last)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", _desk.paragraph)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: Vector4 = _desk.page_margin
	var half: float = _book.size.x / 2.0
	var right: bool = last.size() == 1
	page.position = Vector2(half + margin.z if right else margin.x, margin.y)
	page.size = Vector2(_measure(), 0.0)
	_book.add_child(page)
	last.append(page)
	return page


func _measure() -> float:
	return _book.size.x / 2.0 - _desk.page_margin.x - _desk.page_margin.z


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
	_turns[0].disabled = spread == 0
	_turns[1].disabled = spread == _spreads.size() - 1
	_count.text = tr("rules.page").format({"page": spread + 1, "pages": _spreads.size()})


## The booklet comes up from the Rules control to the middle of the desk; at once under
## reduced motion.
func _rise() -> void:
	_book.scale = Vector2.ONE
	_book.modulate.a = 1.0
	if UiMotion.reduced() or opens_from == null or not opens_from.is_inside_tree():
		return
	var home: Vector2 = _home
	var from: Vector2 = opens_from.get_global_rect().get_center() - global_position
	# Started on screen, it stays there: its corners move in a line to where it lies.
	var small: float = _desk.rise_from
	var pivot: Vector2 = _book.pivot_offset
	from = from.clamp(pivot * small, size - (_book.size - pivot) * small)
	_book.position = from - _book.pivot_offset
	_book.scale = Vector2.ONE * small
	var tween: Tween = UiMotion.hold(self, RISE_META, create_tween().set_parallel(true))
	tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(_book, "position", home, _desk.rise_time)
	tween.tween_property(_book, "scale", Vector2.ONE, _desk.rise_time)


## Two pages of paper with their shadow on the desk and the spine's shade between them.
func _draw_book() -> void:
	var whole: Rect2 = Rect2(Vector2.ZERO, _book.size)
	_book.draw_rect(Rect2(whole.position + _desk.booklet_drop, whole.size), _desk.booklet_shadow)
	var paper: Color = RoomKit.paper()
	var half: float = whole.size.x / 2.0
	for left: float in [0.0, half]:
		var page: Rect2 = Rect2(left, 0.0, half, whole.size.y)
		_book.draw_rect(page, paper)
		_book.draw_rect(page, _desk.page_edge, false, 1.0)
	var steps: int = 12
	for step: int in steps:
		var share: float = 1.0 - float(step) / steps
		var shade: Color = Color(_desk.spine_shade, _desk.spine_shade.a * share * share)
		var off: float = _desk.spine * step / steps
		var wide: float = _desk.spine / steps
		_book.draw_rect(Rect2(half + off, 0.0, wide, whole.size.y), shade)
		_book.draw_rect(Rect2(half - off - wide, 0.0, wide, whole.size.y), shade)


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


## The Close button, which the arrival points at (ADR 0026).
func close_button() -> Button:
	return _close


## The rank order line as shown, for tests.
func rank_order_text() -> String:
	return _order.text


## The rules in force as shown, for tests.
func active_text() -> String:
	return active_rules.text
