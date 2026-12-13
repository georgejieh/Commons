extends GdUnitTestSuite
## The table says what a round's stakes moved: the round's close names it in the one line
## under the result, and the ledger writes it as a row of its own, who paid over how much
## went to whom, so the totals shown once the round is banked add up to the plays above and
## the row. The audit slip shows a caught claim paid nothing, and a pool the brigade took.


func after_test() -> void:
	Settings.set_value("reduced_motion", SettingsStore.DEFAULTS.get("reduced_motion"))


func _moments() -> Array[Node]:
	var moments: TableMoments = auto_free(TableMoments.new())
	var ledger: Ledger = auto_free(Ledger.new())
	var pile: TrickPile = auto_free(TrickPile.new())
	var motion: TableMotion = auto_free(TableMotion.new())
	var player: EventPlayer = auto_free(EventPlayer.new())
	for node: Node in [moments, ledger, pile, motion, player]:
		add_child(node)
	moments.size = Vector2(1920, 1080)
	var names: Dictionary[int, String] = {0: "You", 1: "Wang", 2: "Zhao"}
	var faces: Dictionary[int, Texture2D] = {}
	var seats: Dictionary[int, SeatPanel] = {}
	moments.setup(ledger, pile, motion, player, seats, names, faces)
	ledger.setup(names)
	return [moments, ledger, player]


func _round(event_type: RoundEvent.Type, seat: int) -> RunEvent:
	return RunEvent.wrap(RoundEvent.new(event_type, seat))


## The round's end, with what the run logged after it still queued, as the table receives it.
func _close(landlord: int, winner: int, queued: Array[RunEvent]) -> TableMoments:
	var nodes: Array[Node] = _moments()
	var moments: TableMoments = nodes[0]
	var player: EventPlayer = nodes[2]
	moments.on_event(_round(RoundEvent.Type.ROUND_STARTED, landlord))
	for event: RunEvent in queued:
		player.push(event)
	moments.on_event(_round(RoundEvent.Type.ROUND_ENDED, winner))
	return moments


func test_the_close_says_what_was_taken_and_from_whom() -> void:
	Settings.set_value("reduced_motion", true)
	var rent: RunEvent = RunEvent.new(RunEvent.Type.STAKES_PAID, 1, 1, 228.0)
	# The player is a peasant beside Zhao, under Wang's seat.
	var taken: TableMoments = _close(1, 1, [rent])
	assert_str(taken.callout.shown_sub()).is_equal(
		tr("banner.rent").format({"amount": Strings.score(228.0), "name": "Zhao"})
	)
	var seized: RunEvent = RunEvent.new(RunEvent.Type.STAKES_PAID, 1, 0, 62.0)
	var won: TableMoments = _close(1, 0, [seized])
	assert_str(won.callout.shown_sub()).is_equal(
		tr("banner.seized").format({"amount": Strings.score(62.0), "name": "Zhao"})
	)
	# The player holds the seat.
	var own_rent: RunEvent = RunEvent.new(RunEvent.Type.STAKES_PAID, 0, 1, 228.0)
	assert_str(_close(0, 0, [own_rent]).callout.shown_sub()).is_equal(
		tr("banner.rent.you").format({"amount": Strings.score(228.0)})
	)
	var own_seized: RunEvent = RunEvent.new(RunEvent.Type.STAKES_PAID, 0, 0, 62.0)
	assert_str(_close(0, 2, [own_seized]).callout.shown_sub()).is_equal(
		tr("banner.seized.you").format({"amount": Strings.score(62.0)})
	)
	# Nothing moved: the close says only who won.
	var no_events: Array[RunEvent] = []
	assert_str(_close(1, 2, no_events).callout.shown_sub()).is_equal(tr("banner.peasants_win"))
	# What the next deal brings is not part of this round.
	var later: Array[RunEvent] = [RunEvent.new(RunEvent.Type.DEALT), rent]
	assert_str(_close(1, 1, later).callout.shown_sub()).is_equal(tr("banner.landlord_wins"))


func test_the_ledger_writes_the_stakes_as_a_row_and_its_totals_add_up() -> void:
	var nodes: Array[Node] = _moments()
	var moments: TableMoments = nodes[0]
	var ledger: Ledger = nodes[1]
	ledger.start_round(0)
	ledger.add_play(0, 10.0, 6.0, 1.0, 60.0)
	ledger.add_play(1, 10.0, 3.0, 1.0, 30.0)
	ledger.add_play(2, 15.0, 6.0, 1.0, 90.0)
	var pool: float = ledger.pool()
	# The peasants won, with no multiplier: a third of the landlord's 60 is seized.
	var totals: PackedFloat64Array = PackedFloat64Array([60.0, 30.0, 90.0])
	var moved: float = RoundTotals.stakes(totals, 0, 1)
	moments.on_event(RunEvent.new(RunEvent.Type.STAKES_PAID, 0, 0, moved), true)
	var rows: PackedStringArray = ledger.row_texts()
	assert_int(rows.size()).is_equal(4)
	assert_str(rows[-1]).contains(tr("ledger.seized"))
	# Its line under the head says how much went to whom, in words the row holds alone.
	var to: String = tr("ledger.seized_to").format({"amount": Strings.score(moved)})
	assert_str(ledger.plays.get_parsed_text()).ends_with(to)
	for seat: int in Seats.COUNT:
		ledger.set_final(seat, totals[seat])
	assert_float(ledger.total_of(0)).is_equal(60.0 - moved)
	assert_float(ledger.pool()).is_equal(pool + moved)
	# Rent goes the other way: the landlord's total rises by the row, the pool falls by it.
	ledger.start_round(0)
	ledger.add_play(0, 10.0, 6.0, 1.0, 60.0)
	ledger.add_play(1, 10.0, 3.0, 1.0, 30.0)
	ledger.add_play(2, 15.0, 6.0, 1.0, 90.0)
	totals = PackedFloat64Array([60.0, 30.0, 90.0])
	moved = RoundTotals.stakes(totals, 0, 0)
	moments.on_event(RunEvent.new(RunEvent.Type.STAKES_PAID, 0, 1, moved), true)
	assert_str(ledger.row_texts()[-1]).contains(tr("ledger.rent"))
	to = tr("ledger.rent_to").format({"amount": Strings.score(moved)})
	assert_str(ledger.plays.get_parsed_text()).ends_with(to)
	for seat: int in Seats.COUNT:
		ledger.set_final(seat, totals[seat])
	assert_float(ledger.total_of(0)).is_equal(60.0 + moved)
	assert_float(ledger.pool()).is_equal(120.0 - moved)


func test_the_audit_slip_shows_a_caught_claim_paid_nothing_and_a_pool_taken() -> void:
	var nodes: Array[Node] = _moments()
	var moments: TableMoments = nodes[0]
	var slip: AuditSlip = moments.slip
	moments.on_event(RunEvent.new(RunEvent.Type.NEED_DECLARED, 0, 30))
	moments.on_event(RunEvent.new(RunEvent.Type.NEED_DECLARED, 2, 10))
	moments.on_event(RunEvent.new(RunEvent.Type.AUDITED, 0, 1))
	moments.on_event(RunEvent.new(RunEvent.Type.SHARE_PAID, 0, 0))
	moments.on_event(RunEvent.new(RunEvent.Type.SHARE_PAID, 2, 600))
	assert_str(slip.title_text()).is_equal(tr("audit.title"))
	assert_str(slip.row_text(0)).contains(tr("audit.caught"))
	assert_str(slip.row_text(0)).contains(tr("audit.paid").format({"amount": Strings.score(0)}))
	assert_str(slip.row_text(2)).contains(tr("audit.paid").format({"amount": Strings.score(600)}))
	# Both caught: the brigade takes the pool, and the next split is the Commons' again.
	moments.on_event(RunEvent.new(RunEvent.Type.NEED_DECLARED, 0, 30))
	moments.on_event(RunEvent.new(RunEvent.Type.NEED_DECLARED, 2, 30))
	moments.on_event(RunEvent.new(RunEvent.Type.AUDITED, 0, 1))
	moments.on_event(RunEvent.new(RunEvent.Type.AUDITED, 2, 1))
	moments.on_event(RunEvent.new(RunEvent.Type.COMMONS_FORFEITED, Seats.NONE, 600))
	moments.on_event(RunEvent.new(RunEvent.Type.SHARE_PAID, 0, 0))
	moments.on_event(RunEvent.new(RunEvent.Type.SHARE_PAID, 2, 0))
	assert_str(slip.title_text()).is_equal(tr("audit.forfeit"))
	for seat: int in [0, 2]:
		assert_str(slip.row_text(seat)).contains(tr("audit.caught"))
	slip.clear()
	assert_str(slip.title_text()).is_equal(tr("audit.title"))
