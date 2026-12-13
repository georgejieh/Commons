class_name RoundSummaryScreen
extends Control
## Report on the last finished round: which side won, the player's score, Commons share and
## Quota progress. Opened from the table's menu; Back returns to the table.

## Font size of the stake and bank lines at the standard text size.
const LINE_SIZE: int = 24

var _app: App


## Builds the report for the last finished round; call once when the screen opens.
func open(app: App) -> void:
	_app = app
	var controller: RunController = app.controller
	var state: RunView = controller.run
	var sheet: VBoxContainer = SheetPad.over_board(self, SheetPad.BOARD_WIDTH)
	var last: RoundResult = RoundResult.last(controller.set_events())
	var title_key: String = "round.none"
	if last != null:
		title_key = "round.won" if last.won else "round.lost"
	else:
		last = RoundResult.new()
	var eyebrow: String = tr("round.eyebrow").format({"round": maxi(1, state.round_index())})
	sheet.add_child(ScreenKit.header(eyebrow, tr(title_key)))
	var tiles: Array[Control] = [
		StatTile.rolling(tr("round.score"), last.score),
		StatTile.rolling(tr("round.share"), float(last.share)),
		StatTile.figure(tr("round.progress"), state, RunCorrections.PROGRESS, state.set_progress()),
	]
	sheet.add_child(ScreenKit.row(tiles, 20))
	# Overfulfillment's stake is part of the result: the bank is multiplied or voided.
	if last.staked:
		sheet.add_child(ScreenKit.label(stake_line(last), LINE_SIZE, ScreenKit.RED))
	# Debuff effects on the bank are part of the result too.
	for line: String in debuff_lines(last):
		sheet.add_child(ScreenKit.label(line, LINE_SIZE, ScreenKit.RED))
	var back: Button = ScreenKit.button(tr("round.back"), CommonsTheme.PRIMARY)
	back.pressed.connect(app.back)
	sheet.add_child(back)
	ScreenKit.reveal(sheet)
	back.grab_focus()


## Goes back on cancel (Escape or gamepad B), like the Back button.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenKit.take_cancel(self, event):
		_app.back()


## Text describing what Overfulfillment did to the bank for a result with a stake.
static func stake_line(last: RoundResult) -> String:
	if last.stake_won:
		var amount: String = Strings.score(last.banked)
		return TranslationServer.translate("round.stake.won").format({"amount": amount})
	return TranslationServer.translate("round.stake.lost")


## Lines describing Overtime and Grain Tax effects on `last`.
static func debuff_lines(last: RoundResult) -> PackedStringArray:
	var lines: PackedStringArray = []
	if last.voided:
		lines.append(TranslationServer.translate("round.voided"))
	if last.taxed:
		var amount: String = Strings.score(last.tax)
		lines.append(TranslationServer.translate("round.taxed").format({"amount": amount}))
	return lines
