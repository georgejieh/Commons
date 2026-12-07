class_name Ledger
extends VBoxContainer
## The round's work points, as a scoreboard: the landlord's running total, then the
## Commons pool with each peasant's part of it, then the last few plays: who played what,
## and under it Grain × Rate × Zeal = its score, on one line each so a score is never left
## alone on a line. Rows are made once and reused, so scoring a play instances nothing. A
## seat's total counts up as its play is stamped in. At the stage past the last
## the household's small ledger sits at its foot, with the run's true figures (ADR 0022).
## The page's rules are inked from these lines (LedgerRules): a hairline under each, the
## margin rule left of the names, the column rule left of the scores.

## How many of the round's last plays the ledger keeps a row for.
const MAX_PLAYS: int = 5
## A play's Grain × Rate × Zeal line is set in the condensed face at the least size a
## player must read, so the whole sum and its score fit one line of the ledger.
const SUM_SIZE: int = 16
## The type size of who played what, and of the plays' lines.
const PLAY_SIZE: int = 18
## The condensed face a play's Grain × Rate × Zeal sum is set in.
const SUM_FACE: String = "res://ui/theme/oswald_medium.tres"
## The bold condensed face a play's score is set in.
const SCORE_FACE: String = "res://ui/theme/oswald_bold.tres"
## Rows wrap inside the ledger's paper: from the names to the paper's right edge.
const ROW_WIDTH: float = 250.0
## The widest score the ledger prints (Strings.score keeps every score to as many
## characters as this one); the score column is as wide as it at every text size.
const WIDEST_SCORE: float = 999.9e12

## The household's small ledger, at the panel's foot at the stage past the last.
var books: SmallLedger = SmallLedger.new()
## The most height the ledger's lines may take on its page, or 0 for no limit. Past it the
## oldest plays shown give way, a whole play at a time, all of them if even the newest
## would run off the page (the score's tally has shown it); the type is never set smaller.
var room: float = 0.0

## The round's plays, a line each.
var plays: KeywordText = KeywordText.new()
## The plays' width they were last laid at: a wrap at another width needs another count.
var _laid_width: float = -1.0
## The totals' height above the plays when they were last laid.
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
## How wide the score column is, the widest score with the gap to its rule.
var _score_width: float = 0.0
var _plays_head: Label = Label.new()
var _texts: PackedStringArray = []
var _counting: Tween = null
## The room that keeps the household's small ledger at the panel's foot.
var _foot: Control = Control.new()


func _ready() -> void:
	# The page's lines take no click, so the pencil in its gutter is hit; Commons keeps its own.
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
	# The totals end on an inked rule (LedgerRules); the separator only keeps its room.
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


## One row per seat: who, and the seat's total for the round.
func _add_rows() -> void:
	_totals.resize(Seats.COUNT)
	for seat: int in Seats.COUNT:
		var row: HBoxContainer = HBoxContainer.new()
		var who: Label = Label.new()
		_as_text(who)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(who)
		var amount: Label = Label.new()
		_as_amount(amount)
		row.add_child(amount)
		add_child(row)
		_rows.append(row)
		_amounts.append(amount)


## The round's plays, newest last, in typewriter.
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


## The small ledger's figures from a copy of the run, shown only at the stage past the
## last.
func show_books(state: RunView, target: float) -> void:
	books.show_table(state, target)
	books.fit_across(ROW_WIDTH)
	_foot.visible = books.visible


## Names each seat's row.
func setup(names: Dictionary[int, String]) -> void:
	_names = names
	for seat: int in _rows.size():
		var who: Label = _rows[seat].get_child(0)
		who.text = names.get(seat, "")


## A new round: every total back to zero, and the rows set out by side. With no
## landlord yet, the seats are simply listed.
func start_round(landlord: int) -> void:
	_landlord = landlord
	_totals.fill(0.0)
	_texts.clear()
	_pending_type = ""
	var sided: bool = landlord != Seats.NONE
	_landlord_head.visible = sided
	_commons_head.visible = sided
	var next: int = _landlord_head.get_index() + 1
	if sided:
		move_child(_rows[landlord], next)
		next += 1
		move_child(_commons_head, next)
		next += 1
	for seat: int in _rows.size():
		if seat != landlord:
			move_child(_rows[seat], next)
			next += 1
	_show()


## The next play's hand type, from the play event that comes before its score.
func set_pending(type_text: String) -> void:
	_pending_type = type_text


## Adds a scored play: its seat's total counts up, and the play is written under Plays.
## With a delay, the total holds its old value until the score arrives from the table.
func add_play(
	seat: int, grain: float, rate: float, zeal: float, total: float, delay: float = 0.0
) -> void:
	var before: float = _totals[seat]
	_totals[seat] += total
	var head: String = tr("ledger.play").format(
		{"who": _names.get(seat, ""), "type": _pending_type}
	)
	var sum: String = (
		tr("ledger.sum")
		. format(
			{
				"grain": Strings.score(grain),
				"rate": Strings.factor(rate),
				"zeal": Strings.factor(zeal),
			}
		)
	)
	var percent: int = ScoreTally.scale_percent(grain, rate, zeal, total)
	if percent != ScoreTally.WHOLE:
		sum += " " + tr("ledger.scaled").format({"percent": percent})
	var score: String = tr("ledger.equals").format({"total": Strings.score(total)})
	var faces: Array[String] = [SUM_FACE, Keywords.mark(sum), SCORE_FACE, score]
	var faced: String = "[font=%s]%s [/font][font=%s]%s[/font]" % faces
	var line: String = "[font_size=%d]%s[/font_size]" % [TextSize.px(SUM_SIZE), faced]
	_texts.append("[b]%s[/b]\n%s" % [Keywords.escape(head), line])
	if _texts.size() > MAX_PLAYS:
		_texts.remove_at(0)
	_show()
	var amount: Label = _amounts[seat]
	if delay <= 0.0 or UiMotion.reduced():
		UiMotion.stamp(amount)
		_counting = UiMotion.count(amount, before, _totals[seat], Strings.score)
		return
	amount.text = Strings.score(before)
	_counting = amount.create_tween()
	_counting.tween_interval(delay)
	_counting.tween_callback(UiMotion.stamp.bind(amount))
	_counting.tween_method(
		func(value: float) -> void: amount.text = Strings.score(value),
		before,
		_totals[seat],
		UiMotion.PRESETS.count_time
	)


## The table hurried the scored play this total waits on: it arrives speed times sooner.
func hurry(speed: float) -> void:
	if _counting != null and _counting.is_valid():
		_counting.set_speed_scale(speed)


## The seat's total once the round's end multipliers are in.
func set_final(seat: int, total: float) -> void:
	_totals[seat] = total
	_show()


## Empties the rows and the totals for a new round.
func clear_rows() -> void:
	start_round(Seats.NONE)


## The plays written out, oldest first, as plain text.
func row_texts() -> PackedStringArray:
	return _texts


## The work points a seat has scored this round, for tests.
func total_of(seat: int) -> float:
	return _totals[seat]


## What the peasants have scored between them this round.
func pool() -> float:
	var sum: float = 0.0
	for seat: int in _totals.size():
		if seat != _landlord:
			sum += _totals[seat]
	return sum if _landlord != Seats.NONE else 0.0


## Where a seat's total sits on screen, its middle.
func amount_center(seat: int) -> Vector2:
	var amount: Label = _amounts[seat]
	return amount.global_position + amount.size / 2.0


## Whether the newest score is still counting up.
func is_counting() -> bool:
	return _counting != null and _counting.is_running()


## The baseline of every line written on the page, top to bottom, in the ledger's own
## coordinates: the title, the heads, the rows, then each line of the plays.
func baselines() -> PackedFloat64Array:
	return LedgerRules.baselines(self)


## Where each line's rule is inked: ledger_rule_drop under its baseline.
func rule_ys() -> PackedFloat64Array:
	return LedgerRules.rules_under(baselines())


## Where the margin rule stands, left of the names' ink (LedgerRules.margin_x).
func margin_x() -> float:
	return LedgerRules.margin_x(self)


## Where the column rule stands, left of the score column.
func column_x() -> float:
	return size.x - TableDesk.DESK.ledger_score_inset - _score_width


## The labels that hold a score: the Commons pool's and each seat's total.
func scores() -> Array[Label]:
	var made: Array[Label] = [_pool]
	made.append_array(_amounts)
	return made


func _draw() -> void:
	LedgerRules.draw(self)


## Where the two heavier rules are inked: under the title (x) and under the last row of
## totals (y), where the column rule ends.
func head_rules() -> Vector2:
	return LedgerRules.head_rules(self)


func _show() -> void:
	# A count still rolling would write over a total that has since changed.
	UiMotion.end(_counting)
	_counting = null
	for seat: int in _amounts.size():
		_amounts[seat].text = Strings.score(_totals[seat])
	_pool.text = Strings.score(pool())
	_lay_plays()


## The plays shown, newest last: as many of the last ones as the room holds.
func _lay_plays() -> void:
	_laid_width = plays.size.x
	_laid_board = _board_height()
	var shown: int = _texts.size()
	_write_plays(shown)
	while shown > 0 and _overfull():
		shown -= 1
		_write_plays(shown)
	queue_redraw()


## Writes the last shown plays, with their head and rule only when there is one.
func _write_plays(shown: int) -> void:
	var text: String = "\n".join(_texts.slice(_texts.size() - shown))
	if plays.text != text:
		plays.text = text
	_plays_head.visible = shown > 0
	_rule.visible = shown > 0


## Whether the ledger's lines stand taller than its room.
func _overfull() -> bool:
	if room <= 0.0:
		return false
	var tall: float = plays.get_content_height()
	var parts: int = 1
	for child: Control in get_children():
		if child != plays and child.visible:
			tall += child.get_combined_minimum_size().y
			parts += 1
	return tall + get_theme_constant("separation") * (parts - 1) > room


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


## Each score stands on its row's last line, its baseline the name's or the head's.
func _align_scores() -> void:
	for row: HBoxContainer in [_commons_head] + _rows:
		LedgerRules.align_score(row.get_child(0) as Label, row.get_child(1) as Label)
	# The plays are laid again when the totals above them were measured at another height.
	if _board_height() != _laid_board:
		_lay_plays.call_deferred()
	queue_redraw()


## How tall the title, the heads and the rows stand, the plays and their head left out.
func _board_height() -> float:
	var tall: float = 0.0
	for child: Node in get_children():
		if child is HBoxContainer or child == _title:
			tall += (child as Control).get_combined_minimum_size().y
	return tall
