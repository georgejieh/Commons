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


## Lays both cards on screen, each with its villager's name and portrait.
func build(screen: Control, app: App) -> void:
	for seat: int in [Seats.RIGHT, Seats.LEFT]:
		var panel: SeatPanel = SeatPanel.new()
		panel.setup(seat, app.seat_name(seat), app.seat_portrait(seat, SeatPanel.PICTURE_BOX))
		TableDesk.place(screen, panel, TableDesk.seat_rect(seat))
		seats[seat] = panel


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
	return landlord
