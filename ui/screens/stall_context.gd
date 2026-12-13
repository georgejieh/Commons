class_name StallContext
extends RefCounted
## Shared setup passed to every stall on a shop page. A stall reports a purchase with its
## `spent` signal; a purchase made through the deck sheet is reported by the sheet's `chosen`.

## The app whose run the stalls act on.
var app: App
## The run's controller; every purchase goes through it.
var controller: RunController
## True for the black market, false for the state store.
var market: bool
## The shop's desk, which supplies what is on sale and its prices.
var desk: ShopDesk
## Slip explaining the hovered or focused item.
var slip: DetailSlip
## The page's deck sheet, used for purchases that pick one of the deck's cards.
var deck: DeckSheet
## Returns true while a purchase animation or a question is open; stalls take no input then.
var busy: Callable


func _init(
	shop_app: App, in_market: bool, page_slip: DetailSlip, sheet: DeckSheet, page_busy: Callable
) -> void:
	app = shop_app
	controller = shop_app.controller
	market = in_market
	desk = controller.store.desk(in_market)
	slip = page_slip
	deck = sheet
	busy = page_busy
