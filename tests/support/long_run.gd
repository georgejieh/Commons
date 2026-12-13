class_name LongRun
extends RefCounted
## Sample sizes for heavy checks: the short size by default, the full size when
## COMMONS_LONG=1 (nightly and one-off verification).


static func sample(short: int, full: int) -> int:
	return full if OS.get_environment("COMMONS_LONG") == "1" else short
