class_name AuditFacesEffect
extends ModifierEffect
## Audit Faces: more faces of the audit die trigger an audit, for every claim including the
## holder's. The audit's own cap still applies, so a check is never certain.

## Parameter key: faces added to the audit die's check.
const FACES: String = "faces"


## Returns the parameters the effect needs: the faces added.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([FACES])


## Adds the faces to the audit.
func audit(context: AuditContext) -> void:
	context.faces += parameters[FACES]
