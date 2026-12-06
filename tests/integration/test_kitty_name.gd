extends GdUnitTestSuite
## The kitty's stamped name keeps the foot Standard text gives it at every text size:
## larger, it grows upward, so it never comes down onto the cards laid under it.


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)


func test_the_name_grows_upward_from_one_foot() -> void:
	var feet: Array[float] = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var label: KittyShow = auto_free(KittyShow.new())
		add_child(label)
		label.reset_size()
		var at: Vector2 = KittyShow.name_at(label)
		feet.append(at.y + label.size.y)
		assert_float(at.x + label.size.x / 2.0).is_equal_approx(KittyShow.label_at().x, 0.5)
		if level == 0:
			assert_float(at.y + label.size.y / 2.0).is_equal_approx(KittyShow.label_at().y, 1.0)
		remove_child(label)
	assert_int(feet.size()).is_greater(1)
	for foot: float in feet:
		assert_float(foot).is_equal_approx(feet[0], 0.5)
