class_name BalanceWave
extends RefCounted
## The second-wave content the harness counts (Cadre and Campaign IDs) and the rule for when
## its two collective Campaigns help. Strategies buy these items by their usual rules.

## The sixteen Cadres and three Campaigns of the second wave.
const ITEMS: Array[String] = [
	"night_school",
	"iron_and_coal",
	"advanced_cooperative",
	"double_share_plough",
	"open_accounts",
	"tractor_station",
	"the_gleaners",
	"public_granary",
	"five_year_plan",
	"back_door",
	"informers_reward",
	"forged_seal",
	"loudspeaker",
	"rent_book",
	"grain_speculator",
	"prize_exhibit",
	"self_criticism",
	"relief_grain",
	"false_report",
]
const RELIEF_GRAIN: String = "relief_grain"
const SELF_CRITICISM: String = "self_criticism"


## Returns false for a Campaign that would lower a meter too early: Relief Grain below its
## Famine threshold, Self-Criticism below its Resentment threshold or when its Denunciation
## would end the run. Every other Campaign helps whenever its rules allow.
static func helps(campaign_id: String, state: RunState, params: BalanceParams) -> bool:
	match campaign_id:
		RELIEF_GRAIN:
			return state.famine >= params.relief_famine_at
		SELF_CRITICISM:
			var rise: int = _campaign(campaign_id).parameters[SelfCriticismEffect.DENUNCIATION]
			var safe: bool = state.denunciation + rise < RunDefaults.METERS.denunciation.death
			return safe and state.resentment >= params.criticism_resentment_at
	return true


static func _campaign(campaign_id: String) -> CampaignDef:
	for definition: CampaignDef in RunCampaigns.all():
		if definition.id == campaign_id:
			return definition
	return null
