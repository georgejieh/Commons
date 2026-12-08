class_name StoreCard
extends RefCounted
## One Cadre on a shop's back shelf: a gilt frame (ADR 0044) round the Cadre's art, or the
## printed empty frame it will sit in while it has none, then its name and its full rules
## with every value filled in, then its price tag, hung across the foot; or a sold place
## (EmptyPlace). Each keyword in the rules explains itself on hover, and
## the screen's DetailSlip shows the rules again while the tag is hovered or has focus, so
## keyboard and gamepad read them too. A Cadre that seldom reaches the counter is stamped
## Scarce on its picture (ScarceStamp), and its slip says so.

## The art's height on the card, in pixels.
const ART_HEIGHT: float = 158.0
## The card's padding, both sides together, which the picture is narrower by.
const FACE_INSET: float = 48.0
## The font size of the Cadre's name on the card, readable on a 1080 screen.
const NAME_SIZE: int = 27
## The font size of the Cadre's rules on the card, readable on a 1080 screen.
const RULE_SIZE: int = 17
## Where a card's rules keep the room they were fitted to.
const FITTED: StringName = &"fitted_room"
## Where a card's rules keep the size they fit at on their own, before the row matches it.
const OWN_SIZE: StringName = &"own_size"
## The node name of the rules under the Cadre's name.
const RULES: String = "Rules"


## The card for slot; buy is called with the card's panel when its button is pressed.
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
	# One row, one height, the tallest card's: the frames share a top and a foot, and a
	# shorter card's spare room goes between its words and its tag.
	panel.size_flags_vertical = Control.SIZE_FILL
	var card: VBoxContainer = VBoxContainer.new()
	card.add_theme_constant_override("separation", 6)
	panel.add_child(card)
	var title: String = TranslationServer.translate("modifier.%s.name" % cadre_id)
	var rule: String = ScreenKit.rule_text(controller, cadre_id)
	var picture: Control = face(cadre_id, StoreScreen.CARD.x)
	card.add_child(picture)
	var printed: Control = words(title, rule)
	card.add_child(printed)
	# What the slip says: the rules, and under them that it is scarce when it is.
	var told: String = rule
	if desk.is_scarce(slot):
		var stamp: ScarceStamp = ScarceStamp.new(TranslationServer.translate("store.scarce"), ink)
		stamp.place_on(StoreScreen.CARD.x - FACE_INSET)
		picture.add_child(stamp)
		told += "\n\n" + TranslationServer.translate("store.scarce.note")
	var button: Button = RoomKit.tag_button()
	var coupons: int = controller.run.coupons()
	var why: BuyTicket.Why = BuyTicket.Why.FULL
	if desk.sold_back.has(desk.stock()[slot]):
		why = BuyTicket.Why.SOLD_BACK
	BuyTicket.dress(button, desk.can_buy(slot), desk.price(slot), coupons, why)
	slip.follow(button, title, told, panel)
	card.add_child(button)
	button.pressed.connect(buy.bind(panel))
	RoomAnswer.tips(panel, frame, button)
	RoomAnswer.swings_tag(button, panel)
	var rules: KeywordText = printed.get_node(RULES)
	for piece: Control in [rules, printed, card] as Array[Control]:
		piece.resized.connect(_fit_rules.bind(card, rules))
	return panel


## The Cadre's art across the card's top, or the empty frame it will fill.
static func face(cadre_id: String, wide: float) -> Control:
	var extent: Vector2 = Vector2(wide - FACE_INSET, ART_HEIGHT)
	if not ScreenKit.ART.has_cadre(cadre_id):
		return ArtFrame.new(extent)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ScreenKit.cadre_art(cadre_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = extent
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## The name in dark type, then the rules with their keywords marked, both clear of the
## frame at each side while the picture over them fills it.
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
	var wide: float = StoreScreen.CARD.x - FACE_INSET - RoomKit.ROOM.print_clear * 2.0
	NameFit.apply(name, title, wide, TextSize.px(NAME_SIZE), TextSize.least(NameFit.LEAST))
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


## A card's rules are print in a box of the card's fixed height (ADR 0034, rule 5): what
## the rest of the card leaves them. When at a larger text size they are too tall for it,
## they are set smaller, as far as it takes and never under their Standard size. Nothing is
## measured before they have the card's width, at which they wrap.
static func _fit_rules(card: VBoxContainer, rules: KeywordText) -> void:
	if rules.size.x < StoreScreen.CARD.x - FACE_INSET - 1.0:
		return
	# Setting the type resizes the rules again, and the name above them wraps to its own
	# height only once it has its width: they are fitted once for each room they are left.
	var room: float = rules_room(card)
	var fitted: float = rules.get_meta(FITTED, 0.0)
	if is_equal_approx(room, fitted):
		return
	rules.set_meta(FITTED, room)
	var fits: Callable = func(px: int) -> bool:
		rules.add_theme_font_size_override("normal_font_size", px)
		return rules.get_content_height() <= room
	var own: int = TextSize.fit(RULE_SIZE, RULE_SIZE, fits)
	rules.set_meta(OWN_SIZE, own)
	_match_row(card.get_parent().get_parent(), own)


## Every card in row sets its rules at the smallest size any of them fits at, so a row of
## cards reads at one line pitch; own is the size the card fitted now.
static func _match_row(row: Node, own: int) -> void:
	var least: int = own
	var all: Array[Node] = []
	if row != null:
		for found: Node in row.find_children(RULES, "", true, false):
			if not found.is_queued_for_deletion():
				all.append(found)
	for found: Node in all:
		least = mini(least, int(found.get_meta(OWN_SIZE, least)))
	for found: Node in all:
		(found as Control).add_theme_font_size_override("normal_font_size", least)


## The height a card leaves its rules, in pixels; for tests.
static func rules_room(card: VBoxContainer) -> float:
	var printed: Control = card.find_child(RULES, true, false).get_parent()
	var taken: float = card.get_theme_constant("separation") * (card.get_child_count() - 1)
	for piece: Node in card.get_children() + printed.get_children():
		if piece != printed and piece.name != RULES:
			taken += (piece as Control).get_combined_minimum_size().y
	taken += printed.get_theme_constant("separation") * (printed.get_child_count() - 1)
	return StoreScreen.CARD.y - FACE_INSET - taken
