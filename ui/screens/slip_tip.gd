class_name SlipTip
extends Control
## A drawn thing that explains itself on the table's own slip, as a Cadre's card does
## (Keywords.slip): its tooltip text wrapped at the width every tip keeps
## (Keywords.slip_width()), with its keywords marked and what they mean, where the engine's
## plain tooltip runs its text on one line. TipPlacer stands the slip beside it, off it and
## off stands_on, the card it lies on, and off everything above that card, so a mark's tip
## on a seat card stands under the card and never on the rail over the desk; given a box to
## stand within, it stands on the card's line inside that box (tip_at).

## The card the thing lies on, which its tip keeps off with all above it; null keeps the
## tip off the thing alone.
var stands_on: Control = null
## Where the tip must stand wholly, on screen, as the board inside its brackets for a mark
## on a seat card; empty leaves it to SlipPlacer. With it and a card, the tip stands under
## the card, its left edge on the card's left edge where that fits, else its right edge on
## the card's right edge, so it never slides off the card's line nor past the board.
var within: Rect2 = Rect2()


## The slip the tip shows: the tooltip's text on the table's own paper.
func tip() -> Control:
	return Keywords.slip(tooltip_text)


func _make_custom_tooltip(_for_text: String) -> Object:
	return tip()


## What the tip keeps off, on screen: the thing, and the card it lies on with everything
## above the card.
func tip_keep() -> Rect2:
	var keep: Rect2 = SlipPlacer.on_screen(self)
	if stands_on == null:
		return keep
	var card: Rect2 = SlipPlacer.on_screen(stands_on)
	return keep.merge(card).merge(Rect2(card.position.x, 0.0, card.size.x, 0.0))


## Where the tip of size stands, gap under the card it lies on and the thing: on the card's
## left edge, or its right where the left runs past within, and kept inside within. Only
## for a thing with a card and a box to stand within.
func tip_at(tip_size: Vector2, gap: float) -> Vector2:
	var card: Rect2 = SlipPlacer.on_screen(stands_on)
	var at: Vector2 = Vector2(card.position.x, tip_keep().end.y + gap)
	if at.x + tip_size.x > within.end.x:
		at.x = card.end.x - tip_size.x
	at.x = clampf(at.x, within.position.x, maxf(within.position.x, within.end.x - tip_size.x))
	at.y = clampf(at.y, within.position.y, maxf(within.position.y, within.end.y - tip_size.y))
	return at


## True when the tip stands by tip_at rather than by SlipPlacer.
func stands_within() -> bool:
	return stands_on != null and within.has_area()
