extends WalkBase
## The households' marks on the seat cards (ADR 0048), forced for frames since the demo
## seats no village and never moves a household: each state on a card, the left card bare
## of a placard and the right card with the landlord's placard on, the fullest pair, and a
## mark hovered so its words show. The cards are set back as the run has them after.
## Development only; tools/ never ships.

## Each frame's name and the hunger and watch shown on the left card, then the right.
const STATES: Array[Array] = [
	["table_seat_marks_hungry_watched", [1, 0], [0, 1]],
	["table_seat_marks_starving_marked", [2, 0], [0, 2]],
	["table_seat_marks_both", [1, 1], [2, 2]],
]


## Every frame of the marks, then the cards put back.
func frames(table: Node) -> void:
	var seats: Dictionary = member(table, "seats")
	var right: Object = seats[Seats.RIGHT]
	# One placard, on the right card: the round's own may stand on the left, so the left
	# card is set as the player's teammate under the right's land, as the strip says.
	right.call("set_role", true, false)
	var left: Object = seats[Seats.LEFT]
	left.call("set_role", false, true)
	for row: Array in STATES:
		for seat: int in [Seats.LEFT, Seats.RIGHT]:
			var shown: Array = row[1] if seat == Seats.LEFT else row[2]
			var marks: Object = member(seats[seat], "marks")
			marks.call("show_marks", shown[0], shown[1], true)
		await _frames(30)
		await _shot(row[0])
	var ration: Control = member(member(right, "marks"), "ration")
	await _mouse_move(ration.get_global_rect().get_center(), 0)
	await _frames(90)
	await _shot("table_seat_mark_tip")
	await _mouse_move(Vector2(60, 1040), 0)
	var row_of_seats: Object = member(table, "seat_row")
	row_of_seats.call("refresh", _controller(), member(table, "moments"))
	await _frames(4)
