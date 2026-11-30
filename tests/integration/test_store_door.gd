extends GdUnitTestSuite
## The door to the next Quota (ADR 0044) keeps one colour through rest, hover, focus, press
## and its swing: the drawing it swings to is matched to its rest drawing's paint, and
## nothing tints the door itself.

## How near two average colours must be to read as one, per channel.
const SAME: float = 0.01


func after_test() -> void:
	Settings.set_value("reduced_motion", false)
	ArtStages.stage_override = -1


func test_the_door_keeps_one_colour_as_it_swings() -> void:
	Settings.set_value("reduced_motion", true)
	for stage: int in [0, ArtStages.LAST_STAGE]:
		ArtStages.stage_override = stage
		for shut: bool in [false, true]:
			var door: RoomDoor = _door(shut)
			var where: String = "stage %d %s" % [stage, "market" if shut else "store"]
			var rest: Color = _drawn(door)
			assert_object(door.leaf_ink()).override_failure_message(where).is_equal(Color.WHITE)
			door.mouse_entered.emit()
			assert_float(door.openness()).is_equal(1.0)
			_check_same(_drawn(door), rest, where + " hovered")
			door.mouse_exited.emit()
			door.grab_focus()
			door.button_down.emit()
			_check_same(_drawn(door), rest, where + " focused and pressed")
			for node: CanvasItem in [door, door.leaf_layer] as Array[CanvasItem]:
				assert_object(node.modulate).override_failure_message(where).is_equal(Color.WHITE)
				assert_object(node.self_modulate).is_equal(Color.WHITE)


## The average colour the leaf is drawn in now: its drawing's paint times its ink.
func _drawn(door: RoomDoor) -> Color:
	var shown: String = door.call("_shown")
	return RoomDoor.paint(RoomKit.art(shown)) * door.leaf_ink()


func _check_same(drawn: Color, rest: Color, where: String) -> void:
	for channel: int in 3:
		(
			assert_float(drawn[channel])
			. override_failure_message("%s channel %d" % [where, channel])
			. is_equal_approx(rest[channel], SAME)
		)


func _door(shut: bool) -> RoomDoor:
	var door: RoomDoor = auto_free(RoomDoor.new("Next Quota", shut))
	add_child(door)
	door.stand(Vector2(1920.0, 1080.0), Vector2.ZERO)
	return door
