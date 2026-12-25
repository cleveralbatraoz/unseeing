@tool
extends EditorSceneFormatImporter


func _get_extensions() -> PackedStringArray:
	return PackedStringArray(["sculta"])


func _import_scene(path: String, flags: int, _options: Dictionary) -> Object:
	var executable: String = OS.get_environment("HOME").path_join(".local/bin/sculta")
	if not executable.is_absolute_path() or not FileAccess.file_exists(executable):
		executable = "sculta"
	var version: String = FileAccess.get_file_as_string("res://../.sculta-version").strip_edges()
	var output: Array = []
	var status: int = OS.execute(executable, ["--version"], output, true)
	var installed: String = "".join(output).strip_edges()
	if status != 0 or installed != "sculta " + version:
		push_error("Sculta %s is required to import %s. Got: %s" % [version, path, installed])
		return null
	var work: DirAccess = DirAccess.create_temp("sculta")
	if not work:
		push_error("Cannot create a temporary directory for %s" % path)
		return null
	var glb: String = work.get_current_dir().path_join(path.get_file().get_basename() + ".glb")
	var source: String = ProjectSettings.globalize_path(path)
	var args: PackedStringArray = ["eval", "--scene", "--smooth", "180", "--out", glb, source]
	output.clear()
	status = OS.execute(executable, args, output, true)
	for line: String in output:
		printraw(line)
	if status != 0:
		push_error("Sculta failed to convert %s (exit code %d)" % [path, status])
		return null
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var result: Error = document.append_from_file(glb, state, flags)
	if result != OK:
		push_error("Cannot import %s: %s" % [path, error_string(result)])
		return null
	return document.generate_scene(state)
