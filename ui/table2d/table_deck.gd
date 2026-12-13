class_name TableDeck
extends RefCounted
## The deck sheet at the table, opened from the table menu's Deck entry. The menu has
## already stopped the table's events; they resume when the sheet closes.


## Adds a deck sheet over `table`, opened from `menu`, and returns it.
static func attach(
	table: Control, menu: PauseMenu, controller: RunController, player: EventPlayer
) -> DeckSheet:
	var sheet: DeckSheet = DeckSheet.new()
	table.add_child(sheet)
	sheet.set_deferred("size", Vector2(1920, 1080))
	sheet.setup(controller)
	menu.deck_chosen.connect(sheet.open_deck)
	sheet.closed.connect(func() -> void: player.set_process(true))
	return sheet
