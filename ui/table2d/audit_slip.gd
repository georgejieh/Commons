class_name AuditSlip
extends PanelContainer
## Slip showing the Commons being split: each claim, a seal tinted by the claimant's dice
## while the audit dice roll, the verdict, and the payout. Every claim waits on the dice,
## whether or not it was a lie.

## The slip's width in pixels.
const WIDTH: float = 520.0
## Side length of the verdict seal, in pixels.
const SEAL: float = 34.0
## Number of claim rows; a third claim clears the slip.
const ROWS: int = 2

## Screen position the slip is centred on; left unplaced while (0, 0).
var center: Vector2 = Vector2.ZERO

var _seats: Array[int] = []
var _needs: Dictionary[int, int] = {}
var _verdicts: Dictionary[int, String] = {}
var _claims: Array[Label] = []
var _seals: Array[Panel] = []
var _results: Array[Label] = []
var _paid: Array[Label] = []
var _names: Dictionary[int, String] = {}
var _title: Label = null


func _ready() -> void:
	theme_type_variation = CommonsTheme.SHEET
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_theme_constant_override("separation", 10)
	_title = ScreenKit.styled(tr("audit.title"), CommonsTheme.TITLE)
	box.add_child(_title)
	for _index: int in ROWS:
		var claim_line: Label = ScreenKit.label("", 24)
		claim_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var paid: Label = ScreenKit.label("", 26, ScreenKit.COUPON)
		# A wrapping label in a row shrinks to one letter a line.
		claim_line.autowrap_mode = TextServer.AUTOWRAP_OFF
		paid.autowrap_mode = TextServer.AUTOWRAP_OFF
		var top: HBoxContainer = HBoxContainer.new()
		top.add_child(claim_line)
		top.add_child(paid)
		var seal: Panel = Panel.new()
		seal.custom_minimum_size = Vector2(SEAL, SEAL)
		seal.pivot_offset = Vector2(SEAL, SEAL) / 2.0
		var result: Label = ScreenKit.label("", 22)
		result.autowrap_mode = TextServer.AUTOWRAP_OFF
		seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bottom: HBoxContainer = HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 12)
		bottom.add_child(seal)
		bottom.add_child(result)
		box.add_child(top)
		box.add_child(bottom)
		_claims.append(claim_line)
		_paid.append(paid)
		_seals.append(seal)
		_results.append(result)
	add_child(box)
	visible = false


## Sets the display name printed for each seat's claim, keyed by seat.
func setup(names: Dictionary[int, String]) -> void:
	_names = names


## Adds `seat`'s claim of `need`. Shares are computed over all claims so far, so the
## second claim updates both rows.
func claim(seat: int, need: int) -> void:
	if _seats.size() >= ROWS:
		clear()
	_seats.append(seat)
	_needs[seat] = need
	var total: int = 0
	for other: int in _seats:
		total += _needs[other]
	for index: int in _seats.size():
		var claimant: int = _seats[index]
		var percent: int = NeedPanel.share_percent(_needs[claimant], total - _needs[claimant])
		_claims[index].text = tr("audit.claim").format(
			{"name": _names.get(claimant, ""), "percent": percent}
		)
	var row: int = _seats.size() - 1
	_results[row].text = tr("audit.rolling")
	_paid[row].text = ""
	_tint(row, DiceBowl.tint_for(seat))
	visible = true
	_fit.call_deferred()


## How many claims the slip holds this split.
func claim_count() -> int:
	return _seats.size()


## Marks `seat`'s row as unchecked (its die missed the audit faces) before it is paid.
func mark_unchecked(seat: int) -> void:
	var row: int = _seats.find(seat)
	if row < 0 or _verdicts.has(seat):
		return
	_results[row].text = tr("audit.clear")
	_results[row].add_theme_color_override("font_color", ScreenKit.QUIET)
	_tint(row, ScreenKit.QUIET)


## Records whether `seat`'s claim was a lie (above its fair share).
func set_verdict(seat: int, lied: bool) -> void:
	_verdicts[seat] = "audit.caught" if lied else "audit.honest"


## Stamps `seat`'s verdict seal and writes in its payment `amount`.
func pay(seat: int, amount: int) -> void:
	var row: int = _seats.find(seat)
	if row < 0:
		return
	var key: String = _verdicts.get(seat, "audit.clear")
	_results[row].text = tr(key)
	var color: Color = ScreenKit.QUIET
	if key == "audit.caught":
		color = ScreenKit.SEAL
	elif key == "audit.honest":
		color = ScreenKit.COUPON
	_tint(row, color)
	_results[row].add_theme_color_override("font_color", color)
	_paid[row].text = tr("audit.paid").format({"amount": Strings.score(amount)})
	UiMotion.stamp(_seals[row])
	UiMotion.pulse(_paid[row])


## Marks every claim as caught: nobody is paid and the brigade takes the pool. Replaces the
## title.
func forfeit() -> void:
	_title.text = tr("audit.forfeit")
	_fit.call_deferred()


## The slip's current title.
func title_text() -> String:
	return _title.text


## Empties both rows and forgets the claims, ready for the next audit.
func clear() -> void:
	_title.text = tr("audit.title")
	for row: int in ROWS:
		_claims[row].text = ""
		_results[row].text = ""
		_paid[row].text = ""
		_results[row].add_theme_color_override("font_color", ScreenKit.INK)
	_seats.clear()
	_needs.clear()
	_verdicts.clear()
	visible = false


## Text of `seat`'s row for tests: claim, verdict and payment.
func row_text(seat: int) -> String:
	var row: int = _seats.find(seat)
	if row < 0:
		return ""
	return "%s | %s | %s" % [_claims[row].text, _results[row].text, _paid[row].text]


func _tint(row: int, color: Color) -> void:
	var round_seal: StyleBoxFlat = StyleBoxFlat.new()
	round_seal.bg_color = color
	round_seal.set_corner_radius_all(int(SEAL / 2.0))
	round_seal.border_color = ScreenKit.INK
	round_seal.set_border_width_all(2)
	_seals[row].add_theme_stylebox_override("panel", round_seal)


func _fit() -> void:
	reset_size()
	if center != Vector2.ZERO:
		position = center - size / 2.0
