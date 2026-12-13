extends WalkBase
## Playtest frames of what a deal shows before the bid, in a sandbox restored afterwards.
## Both cases are staged at the bid, since the walk's own run need not reach them: the
## Handicap as the Set's boss with two of a villager's dealt cards set aside (photographed
## on the pile, then after they leave, with the rules slip naming them), and the kitty the
## Tally Clerk shows face up under its note.

## Seconds into the set-aside beat at which it is photographed: as the cards land, and after
## they leave.
const BEAT_SECONDS: Array[float] = [0.5, 2.6]
const ASIDE: int = 2


## Captures the table's frames from the round under way, then restores the run.
func table() -> void:
	var controller: Object = _controller()
	var loop: RunLoop = _loop()
	var deal: DealResult = member(loop, "_deal")
	if deal == null:
		_fail("NO DEAL FOR THE DEAL FRAMES")
		return
	var snapshot: Dictionary = loop.record.to_dict()
	var original_boss_id: String = loop.state.boss_id
	app.call("show_screen", ScreenId.TABLE, true)
	await _frames(20)
	await _until(_idle)
	loop.state.boss_id = "the_handicap"
	var ids: PackedStringArray = []
	for card: CardInstance in deal.hands[1].cards().slice(0, ASIDE):
		deal.set_aside.append(card)
		ids.append(str(card.id()))
	var beats: Object = _part("deal_beats")
	var pile: Object = _part("pile")
	pile.call("clear")
	var aside_event: RunEvent = RunEvent.new(
		RunEvent.Type.CARDS_SET_ASIDE, 0, 0, 0.0, ",".join(ids)
	)
	beats.call("on_event", aside_event, false)
	var waited: float = 0.0
	for index: int in BEAT_SECONDS.size():
		await tree.create_timer(BEAT_SECONDS[index] - waited).timeout
		waited = BEAT_SECONDS[index]
		await _picture("table_set_aside_%d" % index)
	var strip: Object = _part("debuffs")
	strip.call("show_debuffs", controller)
	var line: String = tr("table.set_aside").format(
		{"cards": view(controller, "table").call("set_aside_names")}
	)
	var lines: Object = member(strip, "lines")
	# The slip spells out each rule only in its full form; at the largest text sizes it names
	# the rules alone, and the set-aside line is left out with the boss's rule text.
	var full: bool = int(member(strip, "_form")) == DebuffStrip.Form.FULL
	var has_line: bool = str(lines.call("get_parsed_text")).contains(line)
	_expect(has_line or not full, "NO SET ASIDE ON SLIP")
	await _shot("table_set_aside_slip")
	var kitty: PackedStringArray = []
	for card: CardInstance in deal.kitty:
		kitty.append(str(card.id()))
	pile.call("clear")
	var kitty_event: RunEvent = RunEvent.new(RunEvent.Type.KITTY_SEEN, 0, 0, 0.0, ",".join(kitty))
	beats.call("on_event", kitty_event, false)
	_expect(bool(beats.call("kitty_shown")), "NO KITTY SEEN")
	await _shot("table_kitty_seen")
	deal.set_aside.clear()
	loop.state.boss_id = original_boss_id
	await _restore(snapshot)
