extends GdUnitTestSuite
## The hint slip's sum breaks only before a factor's number: no line of it can start with
## "×" or "=", since each is held to the word before it by a no-break space.

## The strings the hint slip builds its sum from.
const KEYS: Array[String] = ["hand.sum", "hand.scaled"]
## The marks a line may never start with.
const MARKS: Array[String] = ["×", "="]


func test_a_line_of_the_sum_never_starts_with_a_mark() -> void:
	for key: String in KEYS:
		var text: String = TranslationServer.translate(key)
		assert_str(text).is_not_equal(key)
		for mark: String in MARKS:
			var at: int = text.find(mark)
			while at >= 0:
				var seen: String = "%s: a line may start with %s" % [key, mark]
				var held: bool = at > 0 and text[at - 1] == " "
				assert_bool(held).override_failure_message(seen).is_true()
				at = text.find(mark, at + 1)
