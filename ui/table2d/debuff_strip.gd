class_name DebuffStrip
extends PanelContainer
## Paper slip under the right seat listing the rules in force this round: the wild ranks on one
## line, then the round's debuffs, then the boss twist with the cards it set aside, then the
## player's Reforms that change play. It keeps to the room the table gives it and steps down one
## form at a time until it fits: full, by name, by name with the font fitted down (never below
## the standard size) and, if allowed, counted. Hidden while no rule applies.

## Emitted after the rules in force are read again, so the table can lay out the slip's column.
signal shown

## How the slip is laid out, each a step down from the one before: in full, by name, by name
## with the font fitted down, or counted.
enum Form { FULL, NAMED, FITTED, COUNTED }

## Font size of the rules at the standard text size.
const FONT_SIZE: int = 20
## Font size of the group heads at the standard text size.
const HEAD_SIZE: int = 16
## Padding inside the paper's printed border, at the top and bottom.
const PADDING: int = 22
## Padding inside the paper at the left and right. The printed rule is 2 px nearer the side
## than the top, and a line's ascent and descent shift the words, so this puts the words about
## as far inside the rule at the sides as at the top and bottom.
const SIDE: int = 26
## Separator after each name but the last in the named forms. The dot is held to the name
## before it by no-break spaces so a line breaks only after it; where that would end a line on
## a dot, _unhang() breaks the line there instead.
const SEPARATOR: String = "\u00a0\u00a0·  "
## Replaces each space inside a rule's name in the named forms, so a name never breaks.
const NO_BREAK: String = "\u00a0"
## Closes a rule's name before its text so the two never read as one where a line breaks
## between them, at any text size and without its red.
const NAME_END: String = ":"

## The round's wild ranks as the table's events named them; the strip's first line.
var wild_ranks: Array[int] = []
## Most height the slip may take, paper included; the table sets it from its column.
var room: float = INF
## Whether the slip may count its rules when naming them does not fit.
var allow_count: bool = true

## The rules in force, as the slip prints them.
var lines: KeywordText = KeywordText.new()
var _form: Form = Form.FULL
## The rules in force by group: the debuffs, the boss and the table's rules.
var _yours: RuleGroup = RuleGroup.new("table.debuffs")
var _boss: RuleGroup = RuleGroup.new("table.boss")
var _reforms: RuleGroup = RuleGroup.new("table.rules_reforms")
var _groups: Array[RuleGroup] = [_yours, _boss, _reforms]


func _init() -> void:
	var paper: StyleBoxTexture = ScreenKit.paper_style(PADDING)
	paper.content_margin_left = SIDE
	paper.content_margin_right = SIDE
	add_theme_stylebox_override("panel", paper)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.bbcode_enabled = true
	lines.fit_content = true
	lines.scroll_active = false
	lines.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_type(TextSize.px(FONT_SIZE))
	lines.add_theme_font_override("bold_font", ScreenKit.DISPLAY_BOLD)
	lines.add_theme_color_override("default_color", ScreenKit.INK)
	add_child(lines)
	visible = false


## Reads the rules in force from the run again, lays the slip out and emits `shown`.
func show_debuffs(controller: RunController) -> void:
	_yours.rules.clear()
	_reforms.rules = _reform_rules(controller)
	for modifier_id: String in controller.items.active_debuff_ids():
		_yours.rules.append(_rule(controller, modifier_id))
	_boss.rules.clear()
	if not controller.items.boss().is_empty():
		var twist: Rule = _rule(controller, controller.items.boss())
		var aside: String = controller.table.set_aside_names()
		if not aside.is_empty():
			var line: String = tr("table.set_aside").format({"cards": aside})
			twist.text = "%s %s" % [twist.text, Keywords.escape(line)]
		_boss.rules.append(twist)
	refit()
	shown.emit()


## Lays the rules out again in the first form that fits the room now.
func refit() -> void:
	_form = Form.FULL
	_set_type(TextSize.px(FONT_SIZE))
	lines.text = _full()
	visible = not lines.text.is_empty()
	if not visible:
		size = Vector2(size.x, 0.0)
		return
	if _measure() > room and _named_count() > 0:
		lines.text = _by_name()
		_form = Form.NAMED
		if _measure() > room:
			_form = Form.FITTED
			_fit_type()
		if _measure() > room and allow_count:
			_set_type(TextSize.px(FONT_SIZE))
			lines.text = _counted()
			_form = Form.COUNTED
			_fit_type()
	if _form in [Form.NAMED, Form.FITTED]:
		_unhang()
	# The lines' cached minimum size may still be the full form's; reset it and re-sort the paper
	# so the lines' box is never taller than the slip.
	lines.update_minimum_size()
	update_minimum_size()
	size = Vector2(size.x, _measure() if visible else 0.0)
	queue_sort()


## True when the slip as laid out stands within its room.
func fits() -> bool:
	return not visible or _measure() <= room + 0.5


## The form the slip is laid out in now, for tests.
func form() -> Form:
	return _form


## True while the slip names or counts its rules rather than showing them in full.
func is_named() -> bool:
	return _form != Form.FULL


## How many rules the named forms name: the debuffs, the boss and the table's rules.
func _named_count() -> int:
	return _yours.rules.size() + _boss.rules.size() + _reforms.rules.size()


func _fit_type() -> void:
	var fits_at: Callable = func(font_size: int) -> bool:
		_set_type(font_size)
		return _measure() <= room
	_set_type(TextSize.fit(FONT_SIZE, FONT_SIZE, fits_at))


## Every rule in full: the wild ranks' line, then each group under its head.
func _full() -> String:
	var rows: PackedStringArray = _wild_row()
	for group: RuleGroup in _groups:
		if group.rules.is_empty():
			continue
		rows.append(_head(group.head))
		for rule: Rule in group.rules:
			var row: String = _row(rule.name, rule.text)
			# Appeal lifts this round's debuff: it stays listed, struck through.
			if rule.lifted:
				row = "[s]%s[/s]  %s" % [row, Keywords.escape(tr("table.debuff_lifted"))]
			rows.append(row)
	return "\n".join(rows)


## The debuffs and the table's rules by name, each group's head beside its names, a lifted
## debuff struck through, and the line pointing to the Rules sheet. Each place between two
## names whose count is in `breaks` takes a line break instead of SEPARATOR.
func _by_name(breaks: Array[int] = []) -> String:
	var between: int = 0
	var rows: PackedStringArray = _wild_row()
	for group: RuleGroup in _groups:
		if group.rules.is_empty():
			continue
		var names: String = ""
		for index: int in group.rules.size():
			var rule: Rule = group.rules[index]
			var rule_name: String = _name(rule.name.replace(" ", NO_BREAK))
			names += "[s]%s[/s]" % rule_name if rule.lifted else rule_name
			if index < group.rules.size() - 1:
				names += "\n" if breaks.has(between) else SEPARATOR
				between += 1
		rows.append("%s  %s" % [_head(group.head), names])
	var is_single: bool = _named_count() == 1
	rows.append(_sentence(tr("table.rules_named.one" if is_single else "table.rules_named")))
	return "\n".join(rows)


## Breaks the named form's lines where a dot would end a line, one place at a time from the
## first, as the label sets them at its current width.
func _unhang() -> void:
	var breaks: Array[int] = []
	for _tried: int in _named_count():
		_measure()
		var hanging: int = _hanging(breaks)
		if hanging < 0:
			return
		breaks.append(hanging)
		lines.text = _by_name(breaks)


## Count of the first place between two names whose dot ends a line, or -1 for none; places
## in `breaks` hold no dot.
func _hanging(breaks: Array[int]) -> int:
	var parsed: String = lines.get_parsed_text()
	var place: int = 0
	var dot: int = parsed.find("·")
	while dot >= 0:
		while breaks.has(place):
			place += 1
		var after_dot: int = dot + 1
		while after_dot < parsed.length() and parsed[after_dot] in [" ", NO_BREAK]:
			after_dot += 1
		var dot_line: int = lines.get_character_line(dot)
		if after_dot < parsed.length() and lines.get_character_line(after_dot) != dot_line:
			return place
		place += 1
		dot = parsed.find("·", dot + 1)
	return -1


## The wild ranks' line and the count of rules in force, with the pointer to the Rules sheet.
func _counted() -> String:
	var rows: PackedStringArray = _wild_row()
	var count: int = _named_count()
	if count == 1:
		rows.append(_sentence(tr("table.rules_counted.one")))
	else:
		rows.append(_sentence(tr("table.rules_counted").format({"count": count})))
	return "\n".join(rows)


## A sentence of the slip's own with its last two words joined by NO_BREAK, so its last line
## is never a single word.
func _sentence(text: String) -> String:
	return Keywords.escape(WordBox.last_two_held(text))


## The round's wild ranks on one line, such as "Sevens and Queens are wild"; no row when none.
## What a wild card may do is on the Rules sheet.
func _wild_row() -> PackedStringArray:
	var rows: PackedStringArray = []
	if not wild_ranks.is_empty():
		var wild_text: String = Keywords.escape(ReadingText.wild_line(wild_ranks))
		var wild_note: String = Keywords.escape(tr("wild.strip"))
		rows.append(_row(wild_text, wild_note))
	return rows


## Each held Reform whose rule changes how the player's seat plays, such as
## Industrialization.
func _reform_rules(controller: RunController) -> Array[Rule]:
	var rules: Array[Rule] = []
	for reform_id: String in controller.items.table_rule_reforms():
		var rule_name: String = Keywords.escape(controller.texts.reform_name(reform_id))
		var text: String = Keywords.mark(controller.texts.reform_text(reform_id))
		rules.append(Rule.new(rule_name, text, false))
	return rules


func _rule(controller: RunController, modifier_id: String) -> Rule:
	return Rule.new(
		Keywords.escape(controller.texts.modifier_name(modifier_id)),
		Keywords.mark(controller.texts.modifier_text(modifier_id)),
		modifier_id == controller.items.lifted_debuff()
	)


func _head(key: String) -> String:
	return "[font_size=%d]%s[/font_size]" % [TextSize.px(HEAD_SIZE), tr(key).to_upper()]


func _name(rule_name: String) -> String:
	return "[b][color=#%s]%s[/color][/b]" % [ScreenKit.SEAL.to_html(false), rule_name]


## A rule's name, closed by NAME_END, then its text.
func _row(rule_name: String, text: String) -> String:
	return "%s %s" % [_name(rule_name + NAME_END), text]


func _set_type(font_size: int) -> void:
	var type_px: int = maxi(font_size, TextSize.least(FONT_SIZE))
	lines.add_theme_font_size_override("normal_font_size", type_px)
	lines.add_theme_font_size_override("bold_font_size", type_px)


## Height of the slip with its text at its width, paper included.
func _measure() -> float:
	var edges: Vector2 = get_theme_stylebox("panel").get_minimum_size()
	lines.size = Vector2(maxf(size.x - edges.x, 1.0), lines.size.y)
	return lines.get_content_height() + edges.y


## Strikes the lifted debuff off the strip, pressed like ink when `animate` is set.
func strike(controller: RunController, animate: bool) -> void:
	show_debuffs(controller)
	if animate:
		UiMotion.stamp(self)


## Height of the slip now, paper included, or 0 while hidden.
func standing() -> float:
	return _measure() if visible else 0.0


## Font size the rules are set in now.
func type_size() -> int:
	return lines.get_theme_font_size("normal_font_size")


## The plain text shown, its no-break spaces read as spaces, for tests.
func shown_text() -> String:
	return lines.get_parsed_text().replace(NO_BREAK, " ") if visible else ""


## One rule on the slip: its name and text as BBCode, and whether Appeal lifted it.
class Rule:
	extends RefCounted
	## The rule's name.
	var name: String
	## The rule's text, as BBCode.
	var text: String
	## True when Appeal lifted the rule.
	var lifted: bool

	func _init(rule_name: String, rule_text: String, is_lifted: bool) -> void:
		name = rule_name
		text = rule_text
		lifted = is_lifted


## A group of rules under its head's string key.
class RuleGroup:
	extends RefCounted
	## The string key of the group's head.
	var head: String
	## The rules of the group, in the order the slip lists them.
	var rules: Array[Rule] = []

	func _init(head_key: String) -> void:
		head = head_key
