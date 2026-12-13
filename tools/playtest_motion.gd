extends WalkBase
## Playtest frames of the desk's motions, held at fixed points of their clocks: each control's
## motion, then each toy at its furthest point. Everything is returned to rest afterwards.
## Held frames capture a moment in motion, so they are snaps and are not checked for layout.

## Per control: the frame name, the action button's member name, the motion kind and the
## clock points to hold.
const CONTROLS: Array[Array] = [
	["stamp", "play", ThingMotion.Kind.STAMP, [ThingMotion.STAMP_TOP, 0.36, 0.6]],
	["mug", "pass_turn", ThingMotion.Kind.MUG, [0.15, 0.5, 1.0]],
	["glasses", "hint", ThingMotion.Kind.SPECTACLES, [0.0, 1.0]],
	["tile", "sort", ThingMotion.Kind.TILE, [0.0, 0.5, 1.0]],
]
## Clock position (0 to 1) at which each toy's motion reaches furthest.
const FURTHEST: Dictionary[ThingMotion.Kind, float] = {
	ThingMotion.Kind.ROCK: 0.125,
	ThingMotion.Kind.TAP: 0.25,
	ThingMotion.Kind.SQUEEZE: 0.5,
	ThingMotion.Kind.RATTLE: 0.083,
	ThingMotion.Kind.LEAF: 0.5,
	ThingMotion.Kind.RIFFLE: 0.083,
}


## Takes every motion's frames, the controls' first and then the toys'.
func frames(table: Node) -> void:
	var actions: Object = table.get("actions")
	# Nothing is hovered or focused, so each control ends on its resting face.
	(table as Control).get_viewport().gui_release_focus()
	await _mouse_move(Vector2(60, 1040), 0)
	for row: Array in CONTROLS:
		var control: Object = actions.get(row[1])
		var points: Array = row[3]
		# The tile's frames are a real turn: old face at rest, on edge, new face labelled with
		# the new sort. The sort is then turned on until it is back where it started.
		var turns: int = HandView.SORT_KEYS.size() if row[2] == ThingMotion.Kind.TILE else 0
		if turns > 0:
			await _turn_sort(table, control)
		for index: int in points.size():
			await _hold(control, row[2], float(points[index]), "table_%s_%d" % [row[0], index])
		for _turn: int in turns - 1:
			await _turn_sort(table, control)
		await _hold(control, row[2], 0.0 if ThingMotion.is_held(row[2]) else 1.0, "")
	await _booklet_frames(table, actions.get("rules"))
	var hud: Object = member(table, "hud")
	var menu: Object = hud.get("menu")
	await _hold(menu, ThingMotion.Kind.KEYS, ThingMotion.KEYS_FURTHEST, "table_keys_0")
	await _hold(menu, ThingMotion.Kind.KEYS, 0.375, "table_keys_1")
	await _hold(menu, ThingMotion.Kind.KEYS, 1.0, "")
	await _toy_frames(table)


## Presses `tile` to turn the hand's sort once; reports MISS if the sort does not change.
func _turn_sort(table: Node, tile: Object) -> void:
	var hand: Object = member(table, "hand_view")
	var mode: int = int(hand.get("sort_mode"))
	tile.emit_signal("pressed")
	await _frames(2)
	_expect(int(hand.get("sort_mode")) != mode, "SORT TILE DID NOT TURN THE SORT")


## Holds `prop`'s motion at `clock_share` of its clock and takes a frame named `frame_name`,
## unless the name is empty.
func _hold(prop: Object, kind: ThingMotion.Kind, clock_share: float, frame_name: String) -> void:
	var mover: ThingMover = prop.get("mover")
	mover.at(kind, clock_share)
	await _frames(3)
	if not frame_name.is_empty():
		await _snap(frame_name)


## Takes frames of the booklet cover lifting as the spread grows out of it: shut, half out, open.
func _booklet_frames(table: Node, rules: Object) -> void:
	var sheet: Object = member(table, "cheat_sheet")
	var rise: BookletRise = sheet.get("rise")
	var mover: ThingMover = rules.get("mover")
	await _hold(rules, ThingMotion.Kind.BOOKLET, 0.0, "table_booklet_0")
	sheet.call("toggle", _controller())
	for share: float in [0.5, 1.0]:
		rise.stop()
		var center: Vector2 = (rules as Control).get_global_rect().get_center()
		rise.start_at(center - (sheet as Control).global_position)
		rise.at(share)
		mover.at(ThingMotion.Kind.BOOKLET, share)
		await _frames(3)
		await _snap("table_booklet_%d" % (1 if share < 1.0 else 2))
	sheet.set("visible", false)
	await _frames(3)
	mover.at(ThingMotion.Kind.BOOKLET, 0.0)


## Takes a frame of each toy at its furthest point, then returns it to rest.
func _toy_frames(table: Node) -> void:
	var toys: Array[DeskToy] = []
	var toy_names: Array[String] = []
	var hud: Object = member(table, "hud")
	var desk: Object = member(table, "desk")
	var campaigns: Object = member(table, "campaigns")
	var tray: Object = campaigns.get("tray")
	var rack: Dictionary = hud.get("toys")
	for key: String in rack:
		toys.append(rack[key])
		toy_names.append(key)
	for toy: DeskToy in desk.get("toys"):
		toys.append(toy)
		toy_names.append("pencil")
	var weight: DeskToy = campaigns.get("paperweight")
	if weight != null and bool(tray.get("visible")):
		toys.append(weight)
		toy_names.append("paperweight")
	for index: int in toys.size():
		var toy: DeskToy = toys[index]
		toy.at(FURTHEST[toy.kind])
		await _frames(3)
		await _snap("table_toy_%s" % toy_names[index])
		toy.at(1.0)
	await _frames(3)


## Takes a frame of the strip showing the player's role halfway through retracting when a card
## is chosen, then clears the selection. With reduced motion the strip is gone and the frame
## shows that.
func strip_frame(table: Node, hand: Object) -> void:
	var cards: Array = hand.call("cards")
	var first_card: Object = cards[0]
	hand.call("select_only", [int(first_card.call("id"))] as Array[int])
	var desk: Object = table.get("desk")
	var standing: Tween = desk.call("standing")
	if standing != null:
		standing.pause()
		standing.custom_step(UiMotion.PRESETS.select / 2.0)
	await _snap("table_strip_standing_down")
	if standing != null:
		standing.play()
	hand.call("clear")
	await _frames(10)
