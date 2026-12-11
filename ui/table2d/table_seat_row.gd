class_name TableSeatRow
extends RefCounted
## The two villagers' registration cards along the top of the desk glass (ADR 0046): seat
## 1 acts after you, so it lies on your right; seat 2 on your left, the same distance from
## the play's middle. It keeps each card's count, role and intel in step with the events
## as the table plays them, without waiting for the queue to drain.

## Each villager's card by seat.
var seats: Dictionary[int, SeatPanel] = {}
## Each villager's card count as the events played so far leave it.
var _counts: Dictionary[int, int] = {}


## Lays both cards on screen, each with its villager's name, portrait and marks, and keeps
## the marks in step with player's events.
func build(screen: Control, app: App, player: EventPlayer) -> void:
	for seat: int in [Seats.RIGHT, Seats.LEFT]:
		var panel: SeatPanel = SeatPanel.new()
		panel.setup(seat, app.seat_name(seat), app.seat_portrait(seat, SeatPanel.PICTURE_BOX))
		TableDesk.place(screen, panel, TableDesk.seat_rect(seat))
		seats[seat] = panel
	show_marks(app.controller)
	# A replay flushes the queue, so its marks are set with no stamping.
	player.played.connect(
		func(event: RunEvent) -> void: on_event(event, app.controller, player.flushing)
	)


## Each seat's name at the table, the player's "You".
func names(app: App) -> Dictionary[int, String]:
	return {
		Seats.PLAYER: app.tr("ledger.you"),
		Seats.RIGHT: app.seat_name(Seats.RIGHT),
		Seats.LEFT: app.seat_name(Seats.LEFT),
	}


## Each villager's face, for the moments that show it.
func faces(app: App) -> Dictionary[int, Texture2D]:
	var made: Dictionary[int, Texture2D] = {}
	for seat: int in seats:
		made[seat] = app.seat_portrait(seat, Vector2.ONE)
	return made


## A fresh deal: every villager back to a full hand, no role and nothing said.
func deal() -> void:
	for seat: int in seats:
		_counts[seat] = Dealer.HAND_SIZE
	for panel: SeatPanel in seats.values():
		panel.set_count(Dealer.HAND_SIZE)
		panel.set_open()
		panel.say("")


## The cards take their roles as the round starts.
func show_roles(landlord: int) -> void:
	for seat: int in seats:
		seats[seat].set_role(landlord == seat, Seats.teammate(Seats.PLAYER, landlord) == seat)


## A villager's count ticks as cards are taken and played.
func count_cards(seat: int, change: int) -> void:
	if seats.has(seat):
		_counts[seat] = maxi(int(_counts.get(seat, Dealer.HAND_SIZE)) + change, 0)
		seats[seat].set_count(_counts[seat])


## A debuff's move of cards reaches its seat: the giver's count falls and the taker's rises
## with it, as the hand is put right when the cards land. The player's own seat is not here.
func count_passed(event: RunEvent) -> void:
	var moved: int = event.listed().size()
	count_cards(event.seat, -moved)
	count_cards(event.value, moved)


## Every card as the run stands, once the queue has drained: counts, roles, intel and,
## while the seat is open, each villager's bid. Returns the landlord's seat.
func refresh(controller: RunController, moments: TableMoments) -> int:
	var view: SeatView = controller.table.seat_view()
	var landlord: int = controller.run.landlord_seat()
	for seat: int in seats:
		var panel: SeatPanel = seats[seat]
		if view != null:
			panel.set_count(view.public.remaining[seat])
			_counts[seat] = view.public.remaining[seat]
			landlord = view.public.landlord
		var teammate: bool = Seats.teammate(Seats.PLAYER, landlord) == seat
		panel.set_role(landlord == seat, teammate)
		panel.set_intel(IntelText.for_seat(view.info if view != null else null, seat))
		if landlord == Seats.NONE:
			panel.set_open()
			var bid: String = moments.bid_key(seat)
			if not bid.is_empty():
				panel.set_bid(panel.tr(bid))
	show_marks(controller)
	return landlord


## Each household's marks as the run stands (ADR 0048), set straight, with no stamping:
## a household that sits down carrying a state has its marks from the start.
func show_marks(controller: RunController) -> void:
	for seat: int in seats:
		var marks: HouseholdMarks = seats[seat].marks
		marks.show_marks(
			controller.seats.seat_hunger(seat), controller.seats.seat_watch(seat), false
		)


## Stamps a household's watch mark on as the audit that caught it is shown; quiet sets it
## with no motion, as on a replay. Hunger moves only at a Quota's close, which the Set
## summary tells, so its mark is set from the run as the cards are built (ADR 0048).
func on_event(event: RunEvent, controller: RunController, quiet: bool) -> void:
	if event.type != RunEvent.Type.VILLAGER_DENOUNCED:
		return
	if not seats.has(event.seat) or not controller.seats.has_village():
		return
	var marks: HouseholdMarks = seats[event.seat].marks
	var value: int = roundi(event.amount)
	marks.show_marks(marks.shown_hunger(), controller.seats.watch_at(value), not quiet)
