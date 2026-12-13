class_name SearchStyleReport
extends RefCounted
## Writes the CSV row of one villager's match for tools/search_styles.gd: its traits, the
## settings of the run with side B's habit and A's model of it, A's results, what each
## ranking cost, the plays it took by hand type, how close the dealt hands were to the true
## ones, how often its peasant plays left room for its side, B's share of plays of the types
## it adds a bonus to, B's leads of the types it leads by habit, and how a habitual B seat's
## native policy compared with Medium.

const CSV_HEAD: String = (
	"villager,slot,wobble,band,liked,liking,cooperation,deals,seed,budget,first,keep,margin,"
	+ "oversample,doubt,partial,pool,cutoff,against,partner_villager,wild,"
	+ "their_liked,their_size,model,model_size,their_lead,their_villager,model_lead,"
	+ "games,wins,win_rate,std_error,landlord_win_rate,peasant_win_rate,ranked,rollouts_mean,"
	+ "played_rollouts_mean,replays_mean,replayed_decisions_mean,stopped_mean,"
	+ "prep_ms_mean,prep_ms_p95,prep_ms_max,native_ms_mean,native_ms_p95,native_ms_max,"
	+ "lead_legal_median,lead_legal_p95,lead_legal_max,follow_legal_median,follow_legal_p95,"
	+ "follow_legal_max,lead_plays_median,lead_plays_p95,lead_plays_max,follow_plays_median,"
	+ "follow_plays_p95,follow_plays_max,top_taken,top_dropped,policy_taken,expert_same,"
	+ "liked_leads,liked_lead_share"
)
const CSV_TAIL: String = (
	"partner_uniform,partner_inferred,opponent_uniform,opponent_inferred,distinct_share,"
	+ "peasant_ranked,room_true,room_estimate,own_out_share,their_plays,their_liked_share,"
	+ "their_leads,their_liked_lead_share,their_liked_open,their_liked_open_share,"
	+ "their_policy_checked,their_policy_differences,"
	+ "checked,differences,refused,illegal,seconds"
)
const P95: float = 0.95
const MEDIAN: float = 0.5


## Returns the CSV header.
static func header() -> String:
	var names: PackedStringArray = PackedStringArray([CSV_HEAD])
	for type_name: String in Pattern.Type.keys():
		names.append("share_" + type_name.to_lower())
	names.append(CSV_TAIL)
	return ",".join(names)


## Returns the row of `player`'s match `played`, whose deals start at `first_seed`.
## `settings` holds the run's values from `deals` to `model_lead` in the header's order,
## `seconds` the match's time and `their_checks` the habitual B decisions compared with Medium
## and those that differed.
static func row(
	player: SearchStylePlayer,
	played: SearchStrengthMatch,
	settings: Array,
	first_seed: int,
	seconds: float,
	their_checks: Vector2i = Vector2i.ZERO
) -> String:
	var style: SearchStyle = player.style
	var liked: PackedStringArray = PackedStringArray()
	for type: int in style.liking.size():
		if style.liking[type] != 0.0:
			var type_name: String = Pattern.Type.keys()[type]
			liked.append(type_name.to_lower())
	var values: Array = [style.name, style.slot, style.wobble, style.band, "+".join(liked)]
	values.append_array([Array(style.liking).max(), style.cooperation])
	values.append_array(settings)
	values.append_array(_results(player, played))
	for share: float in player.type_shares():
		values.append("%.4f" % share)
	var accuracy: SearchHandAccuracy = player.accuracy
	for relation: int in [SearchHandAccuracy.PARTNER, SearchHandAccuracy.OPPONENT]:
		for dealing: int in [SearchHandAccuracy.UNIFORM, SearchHandAccuracy.INFERRED]:
			values.append("%.4f" % accuracy.mean(dealing, relation))
	values.append("%.4f" % accuracy.distinct_share())
	values.append(player.peasant_ranked)
	values.append("%.4f" % rate(player.room_true, player.peasant_ranked))
	values.append(
		(
			"%.4f"
			% (
				player.room_estimate_sum / player.peasant_ranked
				if player.peasant_ranked > 0
				else 0.0
			)
		)
	)
	values.append("%.4f" % own_out_share(played, first_seed))
	values.append(_total(played.b_type_counts))
	values.append("%.4f" % player.habits.liked_share(played.b_type_counts))
	values.append(played.b_leads)
	values.append("%.4f" % rate(played.b_liked_leads, played.b_leads))
	values.append(played.b_liked_open)
	values.append("%.4f" % rate(played.b_liked_open_taken, played.b_liked_open))
	values.append_array([their_checks.x, their_checks.y])
	values.append_array([player.checked, player.differences, player.refused, played.illegal])
	values.append("%.1f" % seconds)
	var cells: PackedStringArray = PackedStringArray()
	for value: Variant in values:
		cells.append(str(value))
	return ",".join(cells)


## Returns, of the games A won as the peasants, the share in which the seat
## SearchStylePlayer.tested_seat names for the deal went out; 0 when A won none.
static func own_out_share(played: SearchStrengthMatch, first_seed: int) -> float:
	var won: int = 0
	var own: int = 0
	for index: int in played.peasant_out_seats.size():
		var seat: int = played.peasant_out_seats[index]
		if seat == Seats.NONE:
			continue
		won += 1
		if seat == SearchStylePlayer.tested_seat(first_seed + index):
			own += 1
	return rate(own, won)


## Returns the value below which `share` of `values` fall, by the nearest rank; 0 for none.
static func quantile(values: Array, share: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array = values.duplicate()
	sorted.sort()
	return float(sorted[clampi(ceili(share * sorted.size()) - 1, 0, sorted.size() - 1)])


## Returns `count` over `total`, 0 when `total` is 0.
static func rate(count: int, total: int) -> float:
	return float(count) / total if total > 0 else 0.0


# A's results, the ranking costs and times, the plays offered and how the choice relates to
# the ranking.
static func _results(player: SearchStylePlayer, played: SearchStrengthMatch) -> Array:
	var values: Array = [
		played.games,
		played.wins,
		"%.4f" % rate(played.wins, played.games),
		"%.4f" % played.standard_error(),
		"%.4f" % rate(played.landlord_wins, played.landlord_games),
		"%.4f" % rate(played.peasant_wins, played.peasant_games),
		player.ranked,
	]
	for counts: PackedInt32Array in [
		player.rollouts,
		player.played_rollouts,
		player.replays,
		player.replayed_decisions,
		player.stopped
	]:
		values.append("%.1f" % _mean(Array(counts)))
	for times: PackedFloat64Array in [player.prep_ms, player.native_ms]:
		values.append_array(_spread(Array(times), "%.3f"))
	for counts: PackedInt32Array in [
		player.lead_legal, player.follow_legal, player.lead_plays, player.follow_plays
	]:
		values.append_array(
			[quantile(Array(counts), MEDIAN), quantile(Array(counts), P95), _top(Array(counts))]
		)
	for count: int in [player.top_taken, player.top_dropped, player.policy_taken]:
		values.append("%.4f" % rate(count, player.ranked))
	values.append("%.4f" % rate(player.expert_same, player.ranked))
	values.append(player.liked_offered)
	values.append("%.4f" % rate(player.liked_taken, player.liked_offered))
	return values


# Mean, 95th percentile and largest of `values`, each formatted with `format`.
static func _spread(values: Array, format: String) -> Array:
	return [format % _mean(values), format % quantile(values, P95), format % _top(values)]


static func _total(counts: PackedInt32Array) -> int:
	var total: int = 0
	for count: int in counts:
		total += count
	return total


static func _mean(values: Array) -> float:
	var total: float = 0.0
	for value: Variant in values:
		total += float(value)
	return total / values.size() if not values.is_empty() else 0.0


static func _top(values: Array) -> float:
	return float(values.max()) if not values.is_empty() else 0.0
