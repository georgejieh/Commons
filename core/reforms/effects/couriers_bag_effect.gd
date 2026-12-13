class_name CouriersBagEffect
extends ReformEffect
## Courier's Bag: lets the player hold more Campaigns.

## Parameter key: number of extra Campaigns.
const CAMPAIGNS: String = "campaigns"


## Requires the number of extra Campaigns.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CAMPAIGNS])


## Returns the extra Campaigns.
func extra_campaigns() -> int:
	return parameters[CAMPAIGNS]
