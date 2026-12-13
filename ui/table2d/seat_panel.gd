class_name SeatPanel
extends Container
## One villager's card at the table: portrait, name, cards left and role, intel text from
## an information Cadre, and the villager's last words on a scrap under the card. Cards left
## show as a fan of card backs and a count that turns red at 2 and 1. The landlord's
## placard replaces the role line. Speech types out in step with the villager's voice.

## Emitted when the player skips the line typing out, so its voice should stop.
signal speech_skipped(seat: int)
## Emitted when the line typing out finishes or is skipped.
signal speech_finished(seat: int)

## Size of the portrait frame, in pixels.
const PORTRAIT_BOX: Vector2 = Vector2(110, 138)
## Size of the picture inside the frame's 4 px edge, in pixels.
const PICTURE_BOX: Vector2 = Vector2(102, 130)
## Size of one card back in the fan, in pixels.
const BACK_SIZE: Vector2 = Vector2(30, 42)
## Seconds a flashed word stays on the role line.
const FLASH_HOLD: float = 0.9
## Font size of the intel line at Standard text size.
const INTEL_SIZE: int = 17
## Font size of the cards-left count at Standard text size. It shrinks to fit the room
## beside the fan, but never below Standard.
const COUNT_SIZE: int = 26

## The seat this card shows; -1 until setup() is called.
var seat: int = -1
## The card panel itself; the turn's glow takes its shape.
var card: PanelContainer = PanelContainer.new()
## The villager's last words, shown on the scrap under the card.
var speech_line: SeatSpeech = SeatSpeech.new()
## The landlord's placard, shown while the seat is the landlord.
var placard: SeatPlacard = SeatPlacard.new()
## The word label on the placard.
var banner: Label = placard.word
## The villager's name label, beside the portrait.
var name_label: Label = Label.new()
## The cards-left label, which uses words as well as colour.
var count: Label = Label.new()
## The seat's role in the round, or its bid during bidding.
var role: Label = Label.new()
## Text an information Cadre reveals about this villager's hand; empty without one.
var intel_line: Label = Label.new()
## Container for the name, count and role, beside the portrait.
var info: VBoxContainer = VBoxContainer.new()
## The fan of card backs matching the count.
var fan: BackFan = BackFan.new(BACK_SIZE)
## The front card back, which carries the BackEyes overlay.
var back: TextureRect = fan.front
## Row holding the fan and the count.
var count_row: HBoxContainer = HBoxContainer.new()
## Number of cards the seat currently shows.
var shown_cards: int = 0
## Row holding the portrait and the info column.
var row: HBoxContainer = HBoxContainer.new()
## The household's marks drawn over its photograph.
var marks: HouseholdMarks = HouseholdMarks.new()
var _scrap: PanelContainer = RoomKit.panel(RoomParts.SCRAP, RoomShadow.Kind.NONE, Vector4.ZERO)
var _portrait: ClipPortrait = ClipPortrait.new(PICTURE_BOX)
var _picture: TextureRect = _portrait.picture
## True while the intel line is hidden because an armed Campaign is pending.
var _intel_away: bool = false
var _stack: VBoxContainer = VBoxContainer.new()
## The role line's resting text, and the tween that restores it after a flash.
var _role_text: String = ""
var _flash: Tween = null
## The placard's landing stamp tween, kept so a role change can stop it.
var _tag_stamp: Tween = null
## True while no landlord is chosen, so the bidding words are still on the scrap.
var _open: bool = true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.theme_type_variation = CommonsTheme.SHEET
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", SeatPanel._card_box())
	_scrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrap.add_child(speech_line)
	_scrap.self_modulate.a = 0.0
	# Add order sets draw order: scrap, then card over it, then placard over the card.
	add_child(_scrap)
	add_child(card)
	add_child(marks.ration)
	marks.keep_tips_off(card)
	add_child(placard)
	placard.modulate.a = 0.0
	role.item_rect_changed.connect(_lay_placard)
	info.item_rect_changed.connect(_lay_placard, CONNECT_DEFERRED)
	row.add_theme_constant_override("separation", 14)
	_stack.add_theme_constant_override("separation", 6)
	card.add_child(_stack)
	_stack.add_child(row)
	info.add_theme_constant_override("separation", 2)
	info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_build_lines()
	row.add_child(_portrait)
	_portrait.add_child(marks)
	_build_count()
	for child: Control in [name_label, count_row, SeatPlacard.band(role)]:
		info.add_child(child)
	row.add_child(info)
	_stack.add_child(intel_line)
	speech_line.skipped.connect(func() -> void: speech_skipped.emit(seat))
	speech_line.finished.connect(func() -> void: speech_finished.emit(seat))
	speech_line.room_changed.connect(_stand_again)


## Returns the painted area of a square card `card_width` wide, excluding the art's clear
## margin.
static func card_paint(card_width: float) -> Rect2:
	return SeatPanel._card_box().painted_rect(Rect2(0.0, 0.0, card_width, card_width))


static func _card_box() -> RoomBox:
	return RoomBox.new(RoomParts.CARD, RoomShadow.Kind.STANDS, TableDesk.DESK.card_inset)


## Sizes the card to the height its lines need and places the scrap under it.
func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	fit_child_in_rect(card, Rect2(0.0, 0.0, size.x, card.get_combined_minimum_size().y))
	_lay_scrap()
	# The card's children are sorted after this, so place the placard once they have settled.
	_lay_placard.call_deferred()


func _get_minimum_size() -> Vector2:
	var card_min: Vector2 = card.get_combined_minimum_size()
	return Vector2(card_min.x, card_min.y + speech_line.room_under())


## Styles the name, count and role labels.
func _build_lines() -> void:
	name_label.theme_type_variation = CommonsTheme.TITLE
	name_label.add_theme_font_size_override("font_size", TextSize.px(36))
	count.add_theme_font_size_override("font_size", TextSize.px(COUNT_SIZE))
	count.add_theme_color_override("font_color", ScreenKit.INK)
	role.theme_type_variation = CommonsTheme.EYEBROW


## Builds the card fan, count and intel line.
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


## Positions the placard in the role row's band and the ration mark beside the name.
func _lay_placard() -> void:
	placard.lay_in(card, role, fan, name_label)
	var paint: Rect2 = SeatPanel._card_box().painted_rect(Rect2(Vector2.ZERO, card.size))
	marks.lay_ration(card, name_label, paint)


## Sets the seat this card shows, with the villager's name and portrait.
func setup(seat_index: int, display_name: String, portrait: Texture2D = null) -> void:
	seat = seat_index
	name_label.text = display_name
	_picture.texture = portrait


## Shows `cards` left as text ("Only 2 cards", "Last card"), red at two or fewer, so the
## warning does not rely on colour alone. The fan shows as many backs as fit beside the text.
func set_count(cards: int) -> void:
	shown_cards = cards
	var text: String = SeatPanel.count_text(cards)
	if count.text != text and not count.text.is_empty():
		UiMotion.pulse(count)
	count.text = text
	count.add_theme_color_override("font_color", ScreenKit.SEAL if cards <= 2 else ScreenKit.INK)
	# Fit the count to the room beside the portrait, never below Standard size.
	var font: Font = count.get_theme_font("font")
	var gap: float = count_row.get_theme_constant("separation")
	var room: float = _info_room() - BACK_SIZE.x - gap
	var fits: Callable = func(font_size: int) -> bool:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room
	var fitted: int = TextSize.fit(COUNT_SIZE, COUNT_SIZE, fits)
	count.add_theme_font_size_override("font_size", fitted)
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
	fan.show_cards(cards, _info_room() - ceilf(text_width) - gap)


## Returns the cards-left text: "Last card" at one, "Only 2 cards" at two, else "N cards".
static func count_text(cards: int) -> String:
	if cards == 1:
		return TranslationServer.translate("table.card_last")
	var key: String = "table.cards_two" if cards == 2 else "table.cards_left"
	return TranslationServer.translate(key).format({"count": cards})


## Shows the seat's role: the landlord placard, else teammate or peasant. Clears the bidding
## words from the scrap once roles are set.
func set_role(is_landlord: bool, teammate: bool) -> void:
	var was_landlord: bool = placard.modulate.a > 0.5
	# Stop a stamp still landing, or it would show the placard after the seat lost it.
	if _tag_stamp != null and _tag_stamp.is_valid():
		_tag_stamp.kill()
		placard.scale = Vector2.ONE
		placard.rotation = 0.0
	placard.modulate.a = 1.0 if is_landlord else 0.0
	_lay_placard()
	_portrait.show_landlord(is_landlord)
	if is_landlord:
		_rest_role(tr("table.role.landlord"))
	elif teammate:
		_rest_role(tr("table.role.teammate"))
	else:
		_rest_role(tr("table.role.peasant"))
	if _open and not speech_line.is_typing():
		say("")
	_open = false
	# Newly becoming landlord stamps the placard on.
	if is_landlord and not was_landlord:
		_tag_stamp = UiMotion.stamp(placard)
		bump()


## Shows the intel text an information Cadre reveals about this hand; empty hides it.
func set_intel(text: String) -> void:
	intel_line.text = text
	intel_line.visible = not text.is_empty() and not _intel_away
	# Resize the card to fit the line, and shrink it again when the line is cleared.
	fit_intel(TextSize.px(INTEL_SIZE))


## Sets the intel line to `font_size` across the card's inner width, never below its
## Standard size.
func fit_intel(font_size: int) -> void:
	var panel_margins: float = card.get_theme_stylebox("panel").get_minimum_size().x
	intel_line.custom_minimum_size.x = maxf(size.x - panel_margins, 0.0)
	intel_line.add_theme_font_size_override(
		"font_size", maxi(font_size, TextSize.least(INTEL_SIZE))
	)
	_stand_again()


## Hides the intel line without it taking space when `away` is true, or shows it again.
func put_away_intel(away: bool) -> void:
	if away == _intel_away:
		return
	_intel_away = away
	intel_line.visible = not intel_line.text.is_empty() and not away
	_stand_again()


## Resizes the card to the height its lines need, keeping its width. Minimum sizes are
## invalidated by hand, innermost first, because Godot can leave a stale one cached.
func _stand_again() -> void:
	for control: Control in [intel_line, _stack, card, self]:
		control.update_minimum_size()
	size = Vector2(size.x, 0.0)


## Returns true while the intel line is visible.
func has_intel() -> bool:
	return intel_line.visible


## Returns the intel line's current font size.
func intel_size() -> int:
	return intel_line.get_theme_font_size("font_size")


## Returns the intel text, or empty while hidden. Used by tests.
func intel() -> String:
	return intel_line.text if intel_line.visible else ""


## Clears the seat's role and placard because no landlord is chosen yet.
func set_open() -> void:
	set_role(false, false)
	_rest_role("")
	_open = true


## Shows `text` (the seat's bid) in place of its role until a landlord is chosen.
func set_bid(text: String) -> void:
	_rest_role(text)


## Shows `text` on the role line briefly, such as a pass, then restores the role.
func flash(text: String) -> void:
	_show_role(text.to_upper())
	UiMotion.pulse(role)
	UiMotion.end(_flash)
	_flash = create_tween()
	_flash.tween_interval(FLASH_HOLD)
	_flash.tween_callback(func() -> void: _show_role(_role_text))


## Pulses the whole card to show its villager acted.
func bump() -> void:
	UiMotion.pulse(self)


func _rest_role(text: String) -> void:
	_role_text = text.to_upper()
	if _flash == null or not _flash.is_running():
		_show_role(_role_text)


## Sets the role line to `text`, fitted to the room beside the portrait but never below
## Standard size, so the card keeps its width.
func _show_role(text: String) -> void:
	role.text = text
	# The placard replaces the role line; a flashed word shows over it briefly.
	var is_flashed: bool = text != _role_text
	var has_placard: bool = placard.modulate.a > 0.5
	role.modulate.a = 1.0 if is_flashed or not has_placard else 0.0
	placard.visible = not (is_flashed and has_placard)
	var font: Font = role.get_theme_font("font")
	var room: float = _info_room()
	var fits: Callable = func(font_size: int) -> bool:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room
	var base: int = CommonsTheme.STYLE.eyebrow_size
	role.add_theme_font_size_override("font_size", TextSize.fit(base, base, fits))


## Returns the width available beside the portrait, or INF before the card is sized.
func _info_room() -> float:
	if size.x <= 0.0:
		return INF
	var panel_margins: float = card.get_theme_stylebox("panel").get_minimum_size().x
	return size.x - panel_margins - PORTRAIT_BOX.x - row.get_theme_constant("separation")


## Shows `text`, typing it out at the `reveal` times when given.
func say(text: String, reveal: PackedFloat32Array = PackedFloat32Array()) -> void:
	speech_line.say(text, reveal)
	# The scrap is visible only while it holds words.
	_scrap.self_modulate.a = 0.0 if text.is_empty() else 1.0
	_lay_scrap()


func _lay_scrap() -> void:
	fit_child_in_rect(_scrap, speech_line.lay(size.x, card.get_combined_minimum_size().y))


## Shows the rest of a line still typing out. Returns true if one was.
func skip_speech() -> bool:
	return speech_line.skip()


## Returns true while the villager's line is typing out. Used by tests.
func is_typing() -> bool:
	return speech_line.is_typing()


## Returns the number of characters of the current line shown so far.
func shown_characters() -> int:
	return speech_line.shown_characters()


## Flickers the portrait dark for `seconds`. The tween belongs to the picture, so it ends
## with it.
func blink(seconds: float) -> void:
	var tween: Tween = _picture.create_tween()
	tween.tween_property(_picture, "modulate:v", 0.1, seconds * 0.3)
	tween.tween_property(_picture, "modulate:v", 1.0, seconds * 0.7)


## Returns the portrait's screen rect. Used by tests.
func portrait_rect() -> Rect2:
	return _portrait.get_global_rect()


## Returns the villager's last words as shown. Used by tests.
func speech() -> String:
	return speech_line.text
