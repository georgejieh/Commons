class_name StoreCard
extends RefCounted
## Builds one Cadre card for a shop's back shelf: framed art, name, full rules text and a
## price tag, or an EmptyPlace once sold. Keywords explain themselves on hover, and the
## DetailSlip repeats the rules while the tag is hovered or focused. A scarce Cadre gets a
## ScarceStamp and a note in its slip.

## Art height on the card in pixels.
const ART_HEIGHT: float = 158.0
## Total horizontal padding of the card; the picture is this much narrower than the card.
const FACE_INSET: float = 48.0
## Font size of the Cadre's name, readable on a 1080 screen.
const NAME_SIZE: int = 27
## Font size of the Cadre's rules, readable on a 1080 screen.
const RULE_SIZE: int = 17
## Meta key on the rules label: the height the rules were last fitted to.
const FITTED: StringName = &"fitted_room"
## Meta key on the rules label: the font size that fits this card, before the row is matched.
const OWN_SIZE: StringName = &"own_size"
## Node name of the rules label under the Cadre's name.
const RULES: String = "Rules"


## Builds the card for `slot`; `buy` is called with the card's panel when the tag is pressed.
static func make(
	controller: RunController,
	desk: ShopDesk,
	slot: int,
	cadre_id: String,
	slip: DetailSlip,
	buy: Callable,
	ink: Color = ScreenKit.RED
) -> Control:
	if cadre_id.is_empty():
		return EmptyPlace.new(true)
	var frame: RoomBox = RoomBox.new(
		RoomParts.FRAME, RoomShadow.Kind.STANDS, RoomKit.even(RoomKit.ROOM.frame_inset)
	)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", frame)
	panel.custom_minimum_size = StoreScreen.CARD
	# All cards in a row share the tallest card's height; extra room goes between rules and tag.
	panel.size_flags_vertical = Control.SIZE_FILL
	var card: VBoxContainer = VBoxContainer.new()
	card.add_theme_constant_override("separation", 6)
	panel.add_child(card)
	var title: String = TranslationServer.translate("modifier.%s.name" % cadre_id)
	var rule: String = ScreenKit.rule_text(controller, cadre_id)
	var picture: Control = face(cadre_id, StoreScreen.CARD.x)
	card.add_child(picture)
	var words_column: Control = words(title, rule)
	card.add_child(words_column)
	# Slip text: the rules, plus a scarcity note when the Cadre is scarce.
	var slip_text: String = rule
	if desk.is_scarce(slot):
		var stamp: ScarceStamp = ScarceStamp.new(TranslationServer.translate("store.scarce"), ink)
		stamp.place_on(StoreScreen.CARD.x - FACE_INSET)
		picture.add_child(stamp)
		slip_text += "\n\n" + TranslationServer.translate("store.scarce.note")
	var button: Button = RoomKit.tag_button()
	var coupons: int = controller.run.coupons()
	var reason: BuyTicket.Why = BuyTicket.Why.FULL
	if desk.sold_back.has(desk.stock()[slot]):
		reason = BuyTicket.Why.SOLD_BACK
	BuyTicket.dress(button, desk.can_buy(slot), desk.price(slot), coupons, reason)
	slip.follow(button, title, slip_text, panel)
	card.add_child(button)
	button.pressed.connect(buy.bind(panel))
	RoomAnswer.tips(panel, frame, button)
	RoomAnswer.swings_tag(button, panel)
	var rules: KeywordText = words_column.get_node(RULES)
	for piece: Control in [rules, words_column, card] as Array[Control]:
		piece.resized.connect(_fit_rules.bind(card, rules))
	return panel


## The Cadre's art at the top of the card, or an empty frame if it has none.
static func face(cadre_id: String, card_width: float) -> Control:
	var extent: Vector2 = Vector2(card_width - FACE_INSET, ART_HEIGHT)
	if not ScreenKit.ART.has_cadre(cadre_id):
		return ArtFrame.new(extent)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ScreenKit.cadre_art(cadre_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = extent
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## The name and the rules text (keywords marked), inset so they stay clear of the frame.
static func words(title: String, rule: String) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var clear: StyleBoxEmpty = StyleBoxEmpty.new()
	clear.content_margin_left = RoomKit.ROOM.print_clear
	clear.content_margin_right = RoomKit.ROOM.print_clear
	var name: Label = ScreenKit.label(title, NAME_SIZE)
	name.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	name.add_theme_stylebox_override("normal", clear)
	var name_width: float = StoreScreen.CARD.x - FACE_INSET - RoomKit.ROOM.print_clear * 2.0
	NameFit.apply(name, title, name_width, TextSize.px(NAME_SIZE), TextSize.least(NameFit.LEAST))
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(name)
	var rules: KeywordText = KeywordText.new()
	rules.name = RULES
	var px: int = TextSize.px(RULE_SIZE)
	rules.add_theme_font_size_override("normal_font_size", px)
	rules.add_theme_color_override("default_color", ScreenKit.INK)
	rules.add_theme_stylebox_override("normal", clear)
	rules.set_rule(rule)
	column.add_child(rules)
	return column


## Shrinks the rules text until it fits the height the rest of the card leaves it, never
## below the standard size. Does nothing until the rules have the card's width.
static func _fit_rules(card: VBoxContainer, rules: KeywordText) -> void:
	if rules.size.x < StoreScreen.CARD.x - FACE_INSET - 1.0:
		return
	# Changing the font size resizes the rules again, so fit only once per available height.
	var room: float = rules_room(card)
	var fitted: float = rules.get_meta(FITTED, 0.0)
	if is_equal_approx(room, fitted):
		return
	rules.set_meta(FITTED, room)
	var fits: Callable = func(px: int) -> bool:
		rules.add_theme_font_size_override("normal_font_size", px)
		return rules.get_content_height() <= room
	var own_size: int = TextSize.fit(RULE_SIZE, RULE_SIZE, fits)
	rules.set_meta(OWN_SIZE, own_size)
	_match_row(card.get_parent().get_parent(), own_size)


## Sets the rules of every card in `row` to the smallest size any card fits, so the row has
## one line pitch; `own_size` is the size just fitted.
static func _match_row(row: Node, own_size: int) -> void:
	var least: int = own_size
	var all: Array[Node] = []
	if row != null:
		for found: Node in row.find_children(RULES, "", true, false):
			if not found.is_queued_for_deletion():
				all.append(found)
	for found: Node in all:
		least = mini(least, int(found.get_meta(OWN_SIZE, least)))
	for found: Node in all:
		(found as Control).add_theme_font_size_override("normal_font_size", least)


## Height in pixels the card leaves for its rules, for tests.
static func rules_room(card: VBoxContainer) -> float:
	var printed: Control = card.find_child(RULES, true, false).get_parent()
	var used_height: float = card.get_theme_constant("separation") * (card.get_child_count() - 1)
	for piece: Node in card.get_children() + printed.get_children():
		if piece != printed and piece.name != RULES:
			used_height += (piece as Control).get_combined_minimum_size().y
	used_height += printed.get_theme_constant("separation") * (printed.get_child_count() - 1)
	return StoreScreen.CARD.y - FACE_INSET - used_height
