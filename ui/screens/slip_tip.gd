class_name SlipTip
extends Control
## A drawn thing that explains itself on the table's own slip, as a Cadre's card does
## (Keywords.slip): its tooltip text wrapped at the width every tip keeps
## (Keywords.slip_width()), with its keywords marked and what they mean, where the engine's
## plain tooltip runs its text on one line. TipPlacer stands the slip beside it, off it and
## off stands_on, the card it lies on, and off everything above that card, so a mark's tip
## on a seat card stands under the card and never on the rail over the desk.

## The card the thing lies on, which its tip keeps off with all above it; null keeps the
## tip off the thing alone.
var stands_on: Control = null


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
