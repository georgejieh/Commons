class_name TableSeatRow
extends RefCounted
## The two villagers' seat panels along the top of the desk glass. Seat 1 acts after the
## player and sits on the right, seat 2 on the left. It keeps each panel's count, role and
## intel in step with the events as the table plays them, without waiting for the queue to drain.

## Each villager's panel by seat.
var seats: Dictionary[int, SeatPanel] = {}
## Each villager's card count after the events played so far.
var _counts: Dictionary[int, int] = {}


## Adds both panels to `screen`, each with its villager's name, portrait and marks, and keeps
## the marks in step with `player`'s events.
func build(screen: Control, app: App, player: EventPlayer) -> void:
	for seat: int in [Seats.RIGHT, Seats.LEFT]:
		var panel: SeatPanel = SeatPanel.new()
		panel.setup(seat, app.seat_name(seat), app.seat_portrait(seat, SeatPanel.PICTURE_BOX))
		TableDesk.place(screen, panel, TableDesk.seat_rect(seat))
		seats[seat] = panel
	show_marks(app.controller)
	# A replay flushes the queue, so its marks are set without the stamp animation.
	player.played.connect(
		func(event: RunEvent) -> void: on_event(event, app.controller, player.flushing)
	)


## Each seat's display name; the player's seat is "You".
func names(app: App) -> Dictionary[int, String]:
	return {
		Seats.PLAYER: app.tr("ledger.you"),
		Seats.RIGHT: app.seat_name(Seats.RIGHT),
		Seats.LEFT: app.seat_name(Seats.LEFT),
	}


## Each villager's portrait texture by seat.
func faces(app: App) -> Dictionary[int, Texture2D]:
	var portraits: Dictionary[int, Texture2D] = {}
	for seat: int in seats:
		portraits[seat] = app.seat_portrait(seat, Vector2.ONE)
	return portraits


## Resets for a new deal: a full hand for every villager, no role and no speech.
func deal() -> void:
	for seat: int in seats:
		_counts[seat] = Dealer.HAND_SIZE
	for panel: SeatPanel in seats.values():
		panel.set_count(Dealer.HAND_SIZE)
		panel.set_open()
		panel.say("")


## Marks each panel as landlord, teammate or neither, given the landlord's seat.
func show_roles(landlord: int) -> void:
	for seat: int in seats:
		seats[seat].set_role(landlord == seat, Seats.teammate(Seats.PLAYER, landlord) == seat)


## Adds `change` (negative when cards leave) to a villager's card count, never below 0.
func count_cards(seat: int, change: int) -> void:
	if seats.has(seat):
		_counts[seat] = maxi(int(_counts.get(seat, Dealer.HAND_SIZE)) + change, 0)
		seats[seat].set_count(_counts[seat])


## Applies a debuff's card transfer: the giver's count falls and the taker's rises by the
## number of cards moved. The player's own seat is not tracked here.
func count_passed(event: RunEvent) -> void:
	var moved: int = event.listed().size()
	count_cards(event.seat, -moved)
	count_cards(event.value, moved)


## Sets every panel from the run once the queue has drained: counts, roles, intel and, while
## no landlord is chosen, each villager's bid. Returns the landlord's seat.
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


## Sets each household's marks from the run without the stamp animation, so a household
## that sits down already hungry or watched shows its marks from the start.
func show_marks(controller: RunController) -> void:
	for seat: int in seats:
		var marks: HouseholdMarks = seats[seat].marks
		marks.show_marks(
			controller.seats.seat_hunger(seat), controller.seats.seat_watch(seat), false
		)


## Stamps a household's watch mark when the audit that caught it is shown; `quiet` skips the
## animation, as on a replay. Hunger changes only at a Quota's close, so it is not updated here.
func on_event(event: RunEvent, controller: RunController, quiet: bool) -> void:
	if event.type != RunEvent.Type.VILLAGER_DENOUNCED:
		return
	if not seats.has(event.seat) or not controller.seats.has_village():
		return
	var marks: HouseholdMarks = seats[event.seat].marks
	var value: int = roundi(event.amount)
	marks.show_marks(marks.shown_hunger(), controller.seats.watch_at(value), not quiet)
