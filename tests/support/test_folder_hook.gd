extends GdUnitTestSessionHook
## Session hook that removes TestFolder roots: this run's root at shutdown, and at startup
## the roots of earlier runs whose process has ended. Registered in project.godot.


func _init() -> void:
	super("TestFolder", "Removes the test runs' save folders under %s." % TestFolder.ROOT)


func startup(_session: GdUnitTestSession) -> GdUnitResult:
	for pid: String in DirAccess.get_directories_at(TestFolder.ROOT):
		if pid.is_valid_int() and not _alive(int(pid)):
			GdUnitFileAccess.delete_directory(TestFolder.ROOT.path_join(pid))
	return GdUnitResult.success()


func shutdown(_session: GdUnitTestSession) -> GdUnitResult:
	GdUnitFileAccess.delete_directory(TestFolder.run_root())
	return GdUnitResult.success()


## Returns whether process `pid` is running. The engine only knows its own child processes,
## so this asks the operating system.
static func _alive(pid: int) -> bool:
	if pid == OS.get_process_id():
		return true
	var output: Array = []
	if OS.get_name() == "Windows":
		OS.execute("tasklist", ["/FI", "PID eq %d" % pid, "/NH", "/FO", "CSV"], output)
		return str(output).contains('"%d"' % pid)
	return OS.execute("ps", ["-p", str(pid)], output) == 0
