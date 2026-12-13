class_name Ledger
extends VBoxContainer
## Scoreboard of the round's work points: the landlord's total, the Commons pool with each
## peasant's share, then the last few plays (who played what, and Grain × Rate × Zeal = score).
## Rows are created once and reused. A seat's total counts up as its play is scored. At the
## final corruption stage a SmallLedger at the foot shows the run's true figures. LedgerRules
## draws the page's ruled lines from the label positions.

## Maximum number of recent plays shown.
const MAX_PLAYS: int = 5
## Font size of a play's Grain × Rate × Zeal line, the smallest readable size, so the sum
## and score fit on one line.
const SUM_SIZE: int = 16
## Font size of the play lines (who played what).
const PLAY_SIZE: int = 18
## Font resource path for a play's Grain × Rate × Zeal sum.
const SUM_FACE: String = "res://ui/theme/oswald_medium.tres"
## Font resource path for a play's score.
const SCORE_FACE: String = "res://ui/theme/oswald_bold.tres"
## Row wrap width, from the names to the paper's right edge, in pixels.
const ROW_WIDTH: float = 250.0
## The widest score the ledger prints; the score column is sized to fit it.
const WIDEST_SCORE: float = 999.9e12

## The household's small ledger at the foot, shown at the final corruption stage.
var books: SmallLedger = SmallLedger.new()
## Maximum height of the ledger's lines, or 0 for no limit. Beyond it the oldest plays are
## dropped one at a time, all of them if needed; the font size is never reduced.
var room: float = 0.0

## The round's plays, one entry each.
var plays: KeywordText = KeywordText.new()
## Width at which the plays were last laid out; a different width needs a new layout.
var _laid_width: float = -1.0
## Height of the totals above the plays when the plays were last laid out.
var _laid_board: float = -1.0
var _pending_type: String = ""
var _names: Dictionary[int, String] = {}
var _totals: PackedFloat64Array = PackedFloat64Array()
var _landlord: int = Seats.NONE
var _rows: Array[HBoxContainer] = []
var _amounts: Array[Label] = []
var _landlord_head: Label = Label.new()
var _commons_head: HBoxContainer = HBoxContainer.new()
var _pool: Label = Label.new()
var _rule: HSeparator = HSeparator.new()
var _title: Label = Label.new()
## Width of the score column: the widest score plus the gap to its rule.
var _score_width: float = 0.0
var _plays_head: Label = Label.new()
var _texts: PackedStringArray = []
var _counting: Tween = null
## Spacer that keeps the small ledger at the panel's bottom.
var _foot: Control = Control.new()


func _ready() -> void:
	# Ignore clicks so the pencil in the gutter receives them; the Commons label keeps its own.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	custom_minimum_size = Vector2(ROW_WIDTH, 0)
	_title.text = tr("ledger.title")
	_title.add_theme_font_size_override("font_size", TextSize.px(26))
	_title.add_theme_font_override("font", ScreenKit.TYPEWRITER_BOLD)
	_title.add_theme_color_override("font_color", ScreenKit.INK)
	add_child(_title)
	_as_head(_landlord_head, "ledger.landlord")
	_as_head(_plays_head, "ledger.plays")
	_as_amount(_pool)
	add_child(_landlord_head)
	var commons: Label = Label.new()
	_as_head(commons, LedgerRules.pool_head(_commons_head, _pool, ROW_WIDTH))
	commons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	commons.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	commons.tooltip_text = tr("keyword.commons.text")
	commons.mouse_filter = Control.MOUSE_FILTER_STOP
	_commons_head.add_child(commons)
	_commons_head.add_child(_pool)
	add_child(_commons_head)
	_add_rows()
	# LedgerRules draws the rule under the totals; the separator only reserves its space.
	_rule.add_theme_stylebox_override("separator", StyleBoxEmpty.new())
	add_child(_rule)
	add_child(_plays_head)
	_add_plays()
	_foot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.visible = false
	add_child(_foot)
	add_child(books)
	sort_children.connect(_align_scores)
	start_round(Seats.NONE)


## Adds one row per seat: its name and its total for the round.
func _add_rows() -> void:
	_totals.resize(Seats.COUNT)
	for seat: int in Seats.COUNT:
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = Label.new()
		_as_text(name_label)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(name_label)
		var amount: Label = Label.new()
		_as_amount(amount)
		row.add_child(amount)
		add_child(row)
		_rows.append(row)
		_amounts.append(amount)


## Sets up the plays label: typewriter font, newest play last.
func _add_plays() -> void:
	plays.bbcode_enabled = true
	plays.fit_content = true
	plays.scroll_active = false
	plays.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	plays.resized.connect(
		func() -> void:
			if plays.size.x != _laid_width:
				_lay_plays()
			queue_redraw()
	)
	plays.add_theme_font_override("normal_font", ScreenKit.TYPEWRITER)
	plays.add_theme_font_override("bold_font", ScreenKit.TYPEWRITER_BOLD)
	plays.add_theme_font_size_override("normal_font_size", TextSize.px(PLAY_SIZE))
	plays.add_theme_font_size_override("bold_font_size", TextSize.px(PLAY_SIZE))
	plays.add_theme_color_override("default_color", ScreenKit.INK)
	add_child(plays)


## Shows the small ledger's figures from `state` (a copy of the run), only at the final
## corruption stage.
func show_books(state: RunView, target: float) -> void:
	books.show_table(state, target)
	books.fit_across(ROW_WIDTH)
	_foot.visible = books.visible


## Sets each seat's row name from `names`.
func setup(names: Dictionary[int, String]) -> void:
	_names = names
	for seat: int in _rows.size():
		var name_label: Label = _rows[seat].get_child(0)
		name_label.text = names.get(seat, "")


## Starts a round: totals reset to zero, rows ordered landlord first then peasants. With no
## landlord, seats are listed in order.
func start_round(landlord: int) -> void:
	_landlord = landlord
	_totals.fill(0.0)
	_texts.clear()
	_pending_type = ""
	var has_landlord: bool = landlord != Seats.NONE
	_landlord_head.visible = has_landlord
	_commons_head.visible = has_landlord
	var next_index: int = _landlord_head.get_index() + 1
	if has_landlord:
		move_child(_rows[landlord], next_index)
		next_index += 1
		move_child(_commons_head, next_index)
		next_index += 1
	for seat: int in _rows.size():
		if seat != landlord:
			move_child(_rows[seat], next_index)
			next_index += 1
	_show()


## Sets the hand type text for the next scored play (from the play event before its score).
func set_pending(type_text: String) -> void:
	_pending_type = type_text


## Adds a scored play: the seat's total counts up and the play is listed. With `delay`, the
## total keeps its old value until the score arrives from the table.
func add_play(
	seat: int, grain: float, rate: float, zeal: float, total: float, delay: float = 0.0
) -> void:
	var previous_total: float = _totals[seat]
	_totals[seat] += total
	_write(LedgerLines.play(_names.get(seat, ""), _pending_type, grain, rate, zeal, total))
	var amount: Label = _amounts[seat]
	if delay <= 0.0 or UiMotion.reduced():
		UiMotion.stamp(amount)
		_counting = UiMotion.count(amount, previous_total, _totals[seat], Strings.score)
		return
	amount.text = Strings.score(previous_total)
	_counting = amount.create_tween()
	_counting.tween_interval(delay)
	_counting.tween_callback(UiMotion.stamp.bind(amount))
	_counting.tween_method(
		func(value: float) -> void: amount.text = Strings.score(value),
		previous_total,
		_totals[seat],
		UiMotion.PRESETS.count_time
	)


## Adds a row for the round's stakes: rent paid to the landlord (`rent` true) or what was
## seized from the landlord, and how much. The totals include it once final totals arrive.
func add_stakes(rent: bool, amount: float) -> void:
	_write(LedgerLines.stakes(rent, amount))


## Appends a row, dropping the oldest beyond MAX_PLAYS.
func _write(row: String) -> void:
	_texts.append(row)
	if _texts.size() > MAX_PLAYS:
		_texts.remove_at(0)
	_show()


## Speeds up the pending total animation by `speed` after the table hurried the play.
func hurry(speed: float) -> void:
	if _counting != null and _counting.is_valid():
		_counting.set_speed_scale(speed)


## Sets a seat's final total, after end multipliers and stakes.
func set_final(seat: int, total: float) -> void:
	_totals[seat] = total
	_show()


## Resets the rows and totals for a new round.
func clear_rows() -> void:
	start_round(Seats.NONE)


## The play rows as plain text, oldest first.
func row_texts() -> PackedStringArray:
	return _texts


## Work points a seat has scored this round, for tests.
func total_of(seat: int) -> float:
	return _totals[seat]


## Total work points the peasants have scored this round (0 without a landlord).
func pool() -> float:
	var sum: float = 0.0
	for seat: int in _totals.size():
		if seat != _landlord:
			sum += _totals[seat]
	return sum if _landlord != Seats.NONE else 0.0


## Screen position of the middle of a seat's total.
func amount_center(seat: int) -> Vector2:
	var amount: Label = _amounts[seat]
	return amount.global_position + amount.size / 2.0


## True while the newest score is still counting up.
func is_counting() -> bool:
	return _counting != null and _counting.is_running()


## Baseline y of every line on the page, top to bottom, in ledger coordinates: title,
## heads, rows, then each play line.
func baselines() -> PackedFloat64Array:
	return LedgerRules.baselines(self)


## Y positions of each line's rule: `ledger_rule_drop` below its baseline.
func rule_ys() -> PackedFloat64Array:
	return LedgerRules.rules_under(baselines())


## X position of the margin rule, left of the names (LedgerRules.margin_x).
func margin_x() -> float:
	return LedgerRules.margin_x(self)


## X position of the column rule, left of the score column.
func column_x() -> float:
	return size.x - TableDesk.DESK.ledger_score_inset - _score_width


## The score labels: the Commons pool and each seat's total.
func scores() -> Array[Label]:
	var labels: Array[Label] = [_pool]
	labels.append_array(_amounts)
	return labels


func _draw() -> void:
	LedgerRules.draw(self)


## Y positions of the two heavier rules: under the title (x) and under the last row of
## totals (y), where the column rule ends.
func head_rules() -> Vector2:
	return LedgerRules.head_rules(self)


func _show() -> void:
	# A running count would overwrite a total that has since changed.
	UiMotion.end(_counting)
	_counting = null
	for seat: int in _amounts.size():
		_amounts[seat].text = Strings.score(_totals[seat])
	_pool.text = Strings.score(pool())
	_lay_plays()


## Lays out the plays, newest last, showing as many as fit in `room`.
func _lay_plays() -> void:
	_laid_width = plays.size.x
	_laid_board = _board_height()
	var count: int = _texts.size()
	_write_plays(count)
	while count > 0 and _overfull():
		count -= 1
		_write_plays(count)
	queue_redraw()


## Writes the last `count` plays; the head and rule show only if there is at least one.
func _write_plays(count: int) -> void:
	var text: String = "\n".join(_texts.slice(_texts.size() - count))
	if plays.text != text:
		plays.text = text
	_plays_head.visible = count > 0
	_rule.visible = count > 0


## True if the ledger's lines are taller than `room`.
func _overfull() -> bool:
	if room <= 0.0:
		return false
	var total_height: float = plays.get_content_height()
	var visible_count: int = 1
	for child: Control in get_children():
		if child != plays and child.visible:
			total_height += child.get_combined_minimum_size().y
			visible_count += 1
	return total_height + get_theme_constant("separation") * (visible_count - 1) > room


func _as_head(label: Label, key: String) -> void:
	label.text = tr(key).to_upper()
	label.theme_type_variation = CommonsTheme.EYEBROW
	label.add_theme_color_override("font_color", ScreenKit.FAINT_INK)


func _as_text(label: Label) -> void:
	label.add_theme_font_size_override("font_size", TextSize.px(22))
	label.add_theme_font_override("font", ScreenKit.TYPEWRITER)
	label.add_theme_color_override("font_color", ScreenKit.INK)


func _as_amount(label: Label) -> void:
	_as_text(label)
	label.add_theme_font_override("font", ScreenKit.TYPEWRITER_BOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style: StyleBoxEmpty = StyleBoxEmpty.new()
	style.content_margin_right = TableDesk.DESK.ledger_score_inset
	label.add_theme_stylebox_override("normal", style)
	LedgerRules.hold_edge(label)
	_score_width = LedgerRules.score_width(Strings.score(WIDEST_SCORE), TextSize.px(22))
	label.custom_minimum_size.x = _score_width + style.content_margin_right


## Aligns each score's baseline with its row's name or head.
func _align_scores() -> void:
	for row: HBoxContainer in [_commons_head] + _rows:
		LedgerRules.align_score(row.get_child(0) as Label, row.get_child(1) as Label)
	# Re-lay the plays if the totals above them changed height.
	if _board_height() != _laid_board:
		_lay_plays.call_deferred()
	queue_redraw()


## Combined height of the title, heads and rows, excluding the plays and their head.
func _board_height() -> float:
	var total_height: float = 0.0
	for child: Node in get_children():
		if child is HBoxContainer or child == _title:
			total_height += (child as Control).get_combined_minimum_size().y
	return total_height
