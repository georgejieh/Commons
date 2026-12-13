class_name StatTile
extends RefCounted
## Summary tiles: a caption over a large number.


## Tile whose number counts up from 0 to `value`.
static func rolling(caption: String, value: float) -> Control:
	var tile: VBoxContainer = ScreenKit.card(Vector2(240, 0))
	tile.add_child(ScreenKit.eyebrow(caption))
	var number: Label = ScreenKit.styled("", CommonsTheme.TITLE)
	tile.add_child(number)
	UiMotion.count(
		number, 0.0, value, func(current: float) -> String: return Strings.score(current)
	)
	return ScreenKit.card_panel(tile)


## Tile for the run figure `figure_name` (see ShownFigures): a counting number, or its
## words (such as "None reported") when ShownFigures has them.
static func figure(caption: String, state: RunView, figure_name: String, value: float) -> Control:
	var words: String = ShownFigures.tile_text(state, figure_name)
	if words.is_empty():
		return rolling(caption, value)
	var tile: VBoxContainer = ScreenKit.card(Vector2(240, 0))
	tile.add_child(ScreenKit.eyebrow(caption))
	tile.add_child(ScreenKit.styled(words, CommonsTheme.TITLE))
	return ScreenKit.card_panel(tile)
