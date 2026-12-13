class_name FileMode
extends RefCounted
## Decides whether the file detectors act or only log: they act only in a release build.


## True in a build made with a release export template.
static func release_build() -> bool:
	return OS.has_feature("template") and not OS.is_debug_build()
