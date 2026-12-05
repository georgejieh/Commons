class_name SeatPanel
extends Container
## One villager at the table, on their registration card on the desk glass (ADR 0046):
## the portrait under the card's clip, with name, cards left and role level with its top,
## what an information Cadre reveals across the card's width under them (ADR 0034, rule
## 9), and their last words on a torn scrap laid over the card's foot. The cards left
## show as a small fan of backs as well as a figure; the front back carries the dread's
## eye (BackEyes). The landlord's placard is tacked in the role line's place, beside the
## portrait, and the role line steps aside while it is on.
## The card count turns red at 2 and 1 cards and says so in words. A line types out in
## step with the villager's voice (SeatSpeech).

## The player skipped the line typing out, so its voice should stop.
signal speech_skipped(seat: int)
## The line typing out finished or was skipped.
signal speech_finished(seat: int)

## The portrait's frame, in pixels.
const PORTRAIT_BOX: Vector2 = Vector2(110, 138)
## The picture inside the frame, after the frame's 4 px edge, in pixels.
const PICTURE_BOX: Vector2 = Vector2(102, 130)
## A card back in the fan, in pixels.
const BACK_SIZE: Vector2 = Vector2(30, 42)
## Seconds a flashed word stays on the role line.
const FLASH_HOLD: float = 0.9
## What an information Cadre reveals, at Standard.
const INTEL_SIZE: int = 17
## The cards left, at Standard; fitted down, never under Standard, to the room beside the
## fan.
const COUNT_SIZE: int = 26

## The seat this card shows; -1 until setup().
var seat: int = -1
## The registration card itself, which the turn's glow takes the shape of.
var card: PanelContainer = PanelContainer.new()
## The villager's last words, on the scrap over the card's foot.
var speech_line: SeatSpeech = SeatSpeech.new()
## The landlord's placard, shown while the seat holds the land.
var placard: SeatPlacard = SeatPlacard.new()
## The placard's word.
var banner: Label = placard.word
## The villager's name, beside the portrait.
var name_label: Label = Label.new()
## The cards left, in words as well as ink.
var count: Label = Label.new()
## The seat's role in the round, or its bid while the bidding goes on.
var role: Label = Label.new()
## What an information Cadre shows about this villager's hand; empty without one.
var intel_line: Label = Label.new()
## The name, the count and the role, beside the portrait.
var info: VBoxContainer = VBoxContainer.new()
## The fan of card backs by the count.
var fan: BackFan = BackFan.new(BACK_SIZE)
## The front card back, which carries the dread's eye.
var back: TextureRect = fan.front
## The fan and the count, side by side.
var count_row: HBoxContainer = HBoxContainer.new()
## The portrait and the lines beside it.
var row: HBoxContainer = HBoxContainer.new()
var _desk: DeskTop = TableDesk.DESK
var _scrap: PanelContainer = RoomKit.panel(
	RoomParts.SCRAP, RoomShadow.Kind.NONE, TableDesk.DESK.scrap_inset
)
var _portrait: ColorRect = ColorRect.new()
var _picture: TextureRect = TextureRect.new()
var _clip: Control = Control.new()
## True while the intel waits for an armed Campaign to be used or put down (ADR 0034).
var _intel_away: bool = false
var _stack: VBoxContainer = VBoxContainer.new()
## What the role line says at rest, and the tween that puts it back after a flash.
var _role_text: String = ""
var _flash: Tween = null
## The placard's stamp while it lands, so a role that changes first can stop it.
var _tag_stamp: Tween = null
## True while no landlord is chosen, so the bidding's words are still on the scrap.
var _open: bool = true
## The cards left last shown.
var _cards: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.theme_type_variation = CommonsTheme.SHEET
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel", RoomBox.new(RoomParts.CARD, RoomShadow.Kind.STANDS, _desk.card_inset)
	)
	_scrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrap.add_child(speech_line)
	_scrap.self_modulate.a = 0.0
	# The scrap lies over the card's foot, and the placard over both.
	add_child(card)
	add_child(_scrap)
	add_child(placard)
	placard.modulate.a = 0.0
	role.item_rect_changed.connect(_lay_placard)
	row.add_theme_constant_override("separation", 14)
	_stack.add_theme_constant_override("separation", 6)
	card.add_child(_stack)
	_stack.add_child(row)
	info.add_theme_constant_override("separation", 2)
	info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_build_portrait()
	_build_lines()
	row.add_child(_portrait)
	_build_count()
	for child: Control in [name_label, count_row, role]:
		info.add_child(child)
	row.add_child(info)
	_stack.add_child(intel_line)
	speech_line.skipped.connect(func() -> void: speech_skipped.emit(seat))
	speech_line.finished.connect(func() -> void: speech_finished.emit(seat))


## The card above, at the height its lines need, and the scrap over its foot.
func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	fit_child_in_rect(card, Rect2(0.0, 0.0, size.x, card.get_combined_minimum_size().y))
	_lay_scrap()
	# The card's own lines are sorted after this; the placard follows the role line then.
	_lay_placard.call_deferred()


func _get_minimum_size() -> Vector2:
	var tall: Vector2 = card.get_combined_minimum_size()
	var scrap: Vector2 = _scrap.get_combined_minimum_size()
	var tuck: Vector2 = _desk.scrap_tuck
	return Vector2(maxf(tall.x, scrap.x + tuck.x * 2.0), tall.y + scrap.y - tuck.y)


## The portrait on its mount under the card's clip.
func _build_portrait() -> void:
	_portrait.custom_minimum_size = PORTRAIT_BOX
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait.color = ScreenKit.OLD_PAPER
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4
	)
	_portrait.add_child(_picture)
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.draw.connect(_draw_clip)
	_portrait.add_child(_clip)


## The clip holding the portrait to the card, its foot over the portrait's top.
func _draw_clip() -> void:
	var foot: Vector2 = Vector2(PORTRAIT_BOX.x / 2.0, _desk.card_clip * 0.6)
	RailSlip.clip(_clip.get_canvas_item(), foot, _desk.card_clip)


## The name and the role beside the portrait.
func _build_lines() -> void:
	name_label.theme_type_variation = CommonsTheme.TITLE
	name_label.add_theme_font_size_override("font_size", TextSize.px(36))
	count.add_theme_font_size_override("font_size", TextSize.px(COUNT_SIZE))
	count.add_theme_color_override("font_color", ScreenKit.INK)
	role.theme_type_variation = CommonsTheme.EYEBROW


## The fan and count of the cards left, and the intel line under the row.
func _build_count() -> void:
	back.texture = CardBacks.picture(CardBacks.current())
	back.add_child(BackEyes.new())
	fan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_row.add_child(fan)
	count_row.add_child(count)
	intel_line.add_theme_font_size_override("font_size", TextSize.px(INTEL_SIZE))
	intel_line.add_theme_color_override("font_color", ScreenKit.SEAL)
	intel_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intel_line.visible = false


## The placard where the role line stands, in this card's pixels.
func _lay_placard() -> void:
	placard.lay(get_global_transform().affine_inverse() * role.get_global_position())


## Sets the seat this card shows, with the villager's name and portrait.
func setup(seat_index: int, display_name: String, portrait: Texture2D = null) -> void:
	seat = seat_index
	name_label.text = display_name
	_picture.texture = portrait


## The cards left in words as well as red ink (ADR 0035): "Only 2 cards" at two and
## "Last card" at one, so the warning does not rest on colour alone. The fan shows a back
## for each, as many as the room left beside the words holds.
func set_count(cards: int) -> void:
	_cards = cards
	var text: String = SeatPanel.count_text(cards)
	if count.text != text and not count.text.is_empty():
		UiMotion.pulse(count)
	count.text = text
	count.add_theme_color_override("font_color", ScreenKit.SEAL if cards <= 2 else ScreenKit.INK)
	# Print beside the portrait: it fits the room the card leaves, never under Standard.
	var font: Font = count.get_theme_font("font")
	var gap: float = count_row.get_theme_constant("separation")
	var room: float = _info_room() - BACK_SIZE.x - gap
	var fits: Callable = func(font_size: int) -> bool:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room
	var fitted: int = TextSize.fit(COUNT_SIZE, COUNT_SIZE, fits)
	count.add_theme_font_size_override("font_size", fitted)
	var words: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
	fan.show_cards(cards, _info_room() - ceilf(words) - gap)


## The cards-left line for a count: "Last card" at one, "Only 2 cards" at two, else "N cards".
static func count_text(cards: int) -> String:
	if cards == 1:
		return TranslationServer.translate("table.card_last")
	var key: String = "table.cards_two" if cards == 2 else "table.cards_left"
	return TranslationServer.translate(key).format({"count": cards})


## Shows the seat's role: the landlord's placard, else teammate or peasant. The bidding's
## words come off the scrap once the roles are set.
func set_role(is_landlord: bool, teammate: bool) -> void:
	var was_landlord: bool = placard.modulate.a > 0.5
	# A stamp still landing would bring the placard back after the seat lost it.
	if _tag_stamp != null and _tag_stamp.is_valid():
		_tag_stamp.kill()
		placard.scale = Vector2.ONE
		placard.rotation = 0.0
	placard.modulate.a = 1.0 if is_landlord else 0.0
	_lay_placard()
	_portrait.color = ScreenKit.HINT if is_landlord else ScreenKit.OLD_PAPER
	if is_landlord:
		_rest_role(tr("table.role.landlord"))
	elif teammate:
		_rest_role(tr("table.role.teammate"))
	else:
		_rest_role(tr("table.role.peasant"))
	if _open and not speech_line.is_typing():
		say("")
	_open = false
	# Taking the seat tacks the placard to the card.
	if is_landlord and not was_landlord:
		_tag_stamp = UiMotion.stamp(placard)
		bump()


## Shows what an information Cadre reveals about this hand, or nothing.
func set_intel(text: String) -> void:
	intel_line.text = text
	intel_line.visible = not text.is_empty() and not _intel_away
	# The card stands as tall as it needs, shorter again once the line goes.
	fit_intel(TextSize.px(INTEL_SIZE))


## Sets the intel line at font_size, across the card's inner width. Its column may fit it
## down, never under its Standard size (ADR 0034, rule 9).
func fit_intel(font_size: int) -> void:
	var edges: float = card.get_theme_stylebox("panel").get_minimum_size().x
	intel_line.custom_minimum_size.x = maxf(size.x - edges, 0.0)
	intel_line.add_theme_font_size_override(
		"font_size", maxi(font_size, TextSize.least(INTEL_SIZE))
	)
	_stand_again()


## Puts the intel line away, taking no room, or brings it back.
func put_away_intel(away: bool) -> void:
	if away == _intel_away:
		return
	_intel_away = away
	intel_line.visible = not intel_line.text.is_empty() and not away
	_stand_again()


## The card at the height its lines need now, its width kept. Each cached minimum size
## is thrown out by hand, innermost first: Godot can leave a stale one standing.
func _stand_again() -> void:
	for control: Control in [intel_line, _stack, card, self]:
		control.update_minimum_size()
	size = Vector2(size.x, 0.0)


## True while the intel line shows.
func has_intel() -> bool:
	return intel_line.visible


## The type the intel line is set in now, which the column fits to the sheets.
func intel_size() -> int:
	return intel_line.get_theme_font_size("font_size")


## The intel line as shown, or empty while it is hidden, for tests.
func intel() -> String:
	return intel_line.text if intel_line.visible else ""


## No landlord is chosen yet: the seat has no role, so its line says nothing until the
## seat bids, and the placard comes down. A seat is no peasant while the landlord seat is
## open.
func set_open() -> void:
	set_role(false, false)
	_rest_role("")
	_open = true


## Says what the seat did in the bidding, in place of its role, until a landlord is
## chosen and every seat has a role to show.
func set_bid(text: String) -> void:
	_rest_role(text)


## Shows text on the role line for a moment, such as a pass, then the role again.
func flash(text: String) -> void:
	_show_role(text.to_upper())
	UiMotion.pulse(role)
	UiMotion.end(_flash)
	_flash = create_tween()
	_flash.tween_interval(FLASH_HOLD)
	_flash.tween_callback(func() -> void: _show_role(_role_text))


## A small swell of the whole card, when its villager does something.
func bump() -> void:
	UiMotion.pulse(self)


func _rest_role(text: String) -> void:
	_role_text = text.to_upper()
	if _flash == null or not _flash.is_running():
		_show_role(_role_text)


## The role line is print on the sheet beside the portrait (ADR 0034): it fits the room
## the sheet leaves it, never under its Standard size, so the sheet keeps its width.
func _show_role(text: String) -> void:
	role.text = text
	# The placard stands in the role line's place; a flashed word shows over it for a moment.
	var flashed: bool = text != _role_text
	var tacked: bool = placard.modulate.a > 0.5
	role.modulate.a = 1.0 if flashed or not tacked else 0.0
	placard.visible = not (flashed and tacked)
	var font: Font = role.get_theme_font("font")
	var room: float = _info_room()
	var fits: Callable = func(font_size: int) -> bool:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room
	var base: int = CommonsTheme.STYLE.eyebrow_size
	role.add_theme_font_size_override("font_size", TextSize.fit(base, base, fits))


## The width beside the portrait inside the sheet, or no limit before the sheet is sized.
func _info_room() -> float:
	if size.x <= 0.0:
		return INF
	var edges: float = card.get_theme_stylebox("panel").get_minimum_size().x
	return size.x - edges - PORTRAIT_BOX.x - row.get_theme_constant("separation")


## Shows a line, typing out at the voice plan's reveal times when it has them.
func say(text: String, reveal: PackedFloat32Array = PackedFloat32Array()) -> void:
	speech_line.say(text, reveal)
	# The scrap shows only while it holds words, at once as wide as they need.
	_scrap.self_modulate.a = 0.0 if text.is_empty() else 1.0
	_lay_scrap()


func _lay_scrap() -> void:
	fit_child_in_rect(_scrap, speech_line.scrap_rect(size.x, card.get_combined_minimum_size().y))


## Shows the rest of a line still typing out. True if one was.
func skip_speech() -> bool:
	return speech_line.skip()


## True while the villager's line is still typing out, for tests.
func is_typing() -> bool:
	return speech_line.is_typing()


## Characters of the current line shown so far.
func shown_characters() -> int:
	return speech_line.shown_characters()


## Dims the portrait for a moment, as a flicker. The tween belongs to the picture, so it
## dies with it.
func blink(seconds: float) -> void:
	var tween: Tween = _picture.create_tween()
	tween.tween_property(_picture, "modulate:v", 0.1, seconds * 0.3)
	tween.tween_property(_picture, "modulate:v", 1.0, seconds * 0.7)


## The portrait's box on screen, for tests.
func portrait_rect() -> Rect2:
	return _portrait.get_global_rect()


## The villager's last words as shown, for tests.
func speech() -> String:
	return speech_line.text
