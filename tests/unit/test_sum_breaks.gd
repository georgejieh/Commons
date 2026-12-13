extends GdUnitTestSuite
## SumLines splits a written sum: one line if it fits; otherwise the factors on one line and
## the total on the next, starting with "="; if the factors alone do not fit, they break
## after a "×", longer part first. No line is a lone operator. A line fits here if it has
## at most a given number of characters.

## A sum as the hint slip writes it, with spaces where it may break.
const SUM: String = "60 Grain × 7 Rate × 1 Zeal = 420"
## The same sum with a debuff's cut after the total.
const CUT: String = "60 Grain × 7 Rate × 1 Zeal = 420 (after × 80%)"


func _lines(sum: String, chars: int) -> PackedStringArray:
	var fits: Callable = func(line: String) -> bool: return line.length() <= chars
	var broken_lines: PackedStringArray = []
	for line: String in SumLines.lines_of(sum, fits):
		broken_lines.append(line.replace(SumLines.NO_BREAK, " "))
	return broken_lines


func test_a_sum_that_fits_stays_on_one_line() -> void:
	assert_array(_lines(SUM, SUM.length())).is_equal(PackedStringArray([SUM]))


func test_the_total_takes_a_line_of_its_own() -> void:
	var lines: PackedStringArray = _lines(SUM, SUM.length() - 1)
	assert_array(lines).is_equal(PackedStringArray(["60 Grain × 7 Rate × 1 Zeal", "= 420"]))


func test_factors_that_do_not_fit_break_after_a_times_the_longer_part_first() -> void:
	var lines: PackedStringArray = _lines(SUM, 20)
	var expected: PackedStringArray = ["60 Grain × 7 Rate ×", "1 Zeal", "= 420"]
	assert_array(lines).is_equal(expected)


func test_a_cut_stays_with_the_total() -> void:
	var lines: PackedStringArray = _lines(CUT, 30)
	var expected: PackedStringArray = ["60 Grain × 7 Rate × 1 Zeal", "= 420 (after × 80%)"]
	assert_array(lines).is_equal(expected)


func test_no_line_is_a_lone_operator_and_only_its_breaks_are_breakable() -> void:
	for chars: int in range(1, CUT.length() + 1):
		for line: String in SumLines.lines_of(
			CUT, func(candidate: String) -> bool: return candidate.length() <= chars
		):
			var bare: String = line.replace(SumLines.NO_BREAK, " ").strip_edges()
			assert_bool(bare in ["×", "="]).is_false()
			if not line.begins_with("="):
				assert_bool(line.contains(" ")).is_false()


func test_the_hint_slips_sum_is_laid_by_its_spaces() -> void:
	var sum: String = TranslationServer.translate("hand.sum")
	assert_str(sum).contains(SumLines.TIMES).contains(SumLines.EQUALS)
	var scaled: String = TranslationServer.translate("hand.scaled")
	assert_str(scaled).not_contains(SumLines.TIMES)
