class_name EnvelopeExchange
extends RefCounted
## Handles keeping an envelope card for the deck: the deck sheet opens on an ExchangeChoice
## and the pick is sent only once the player confirms the deck card to give up. Backing out
## leaves the envelope open with nothing changed.

var _sheet: DeckSheet
## Called with the item's index once the exchange is made.
var _kept: Callable
## Called with the item's index when the player backs out.
var _backed: Callable
var _pending: int = -1


func _init(sheet: DeckSheet, kept: Callable, backed: Callable) -> void:
	_sheet = sheet
	_kept = kept
	_backed = backed


## True while the sheet is asking which deck card the item replaces.
func is_open() -> bool:
	return _pending >= 0


## Opens the deck sheet to choose the deck card that the shelf's item at `index` replaces.
func ask(controller: RunController, shelf: EnvelopeShelf, index: int) -> void:
	_pending = index
	var refuse: Callable = func(deck_card: int) -> String:
		return shelf.exchange_refusal(index, deck_card)
	var act: Callable = func(deck_card: int) -> int:
		return controller.envelope_pick(index, deck_card)
	var confirm: String = tr("exchange.confirm.kept")
	_sheet.chosen.connect(_on_chosen, CONNECT_ONE_SHOT)
	_sheet.closed.connect(_on_closed, CONNECT_ONE_SHOT)
	_sheet.open_choice(ExchangeChoice.new(shelf.card(index), confirm, refuse, act))


func _on_chosen(_card_id: int) -> void:
	if _sheet.closed.is_connected(_on_closed):
		_sheet.closed.disconnect(_on_closed)
	var index: int = _pending
	_pending = -1
	_kept.call(index)


func _on_closed() -> void:
	if _sheet.chosen.is_connected(_on_chosen):
		_sheet.chosen.disconnect(_on_chosen)
	var index: int = _pending
	_pending = -1
	_backed.call(index)
