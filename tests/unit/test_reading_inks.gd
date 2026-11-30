extends GdUnitTestSuite
## Words printed in colour on paper read at 4.5:1 (WCAG 2.2): the red of a warning on the
## room's paper and on a Campaign leaflet's, from the cleanest paper to the most worn.


func test_the_warning_red_reads_on_every_paper() -> void:
	var grounds: Dictionary[String, Color] = {
		"room clean": RoomKit.ROOM.paper_clean,
		"room worn": RoomKit.ROOM.paper_worn,
		"leaflet clean": CampaignPaper.paper(BowlGrime.BASE_WEAR),
		"leaflet worn": CampaignPaper.paper(1.0),
	}
	for ground: String in grounds:
		(
			assert_float(Contrast.ratio(ScreenKit.WARNING_RED, grounds[ground]))
			. override_failure_message(ground)
			. is_greater_equal(Contrast.READS)
		)
