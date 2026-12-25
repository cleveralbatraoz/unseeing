@tool
extends EditorSceneFormatImporter

const VERSION: String = "v0.5.1"
const RELEASE: String = "https://github.com/wrong-nebula/sculta/releases/download/"
const MAC_SHA256: String = "2b716db7aa8a5c8d9ea62dedef3061edc72f3fa901c6db7712acef8a886c61db"
const LINUX_SHA256: String = "21dab1a66b001a521b266c1b82877d50501f5e684f0ff15185d5ae989104d10d"


func _get_extensions() -> PackedStringArray:
	return PackedStringArray(["sculta"])


func _import_scene(path: String, flags: int, _options: Dictionary) -> Object:
	var work: DirAccess = DirAccess.create_temp("sculta")
	if not work or not _extract(work.get_current_dir()):
		push_error("Cannot prepare Sculta %s for %s" % [VERSION, path])
		return null
	var executable: String = work.get_current_dir().path_join("sculta")
	var glb: String = work.get_current_dir().path_join(path.get_file().get_basename() + ".glb")
	var source: String = ProjectSettings.globalize_path(path)
	if not _run(executable, ["eval", "--scene", "--smooth", "180", "--out", glb, source]):
		return null
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var status: Error = document.append_from_file(glb, state, flags)
	if status != OK:
		push_error("Cannot import %s: %s" % [path, error_string(status)])
		return null
	return document.generate_scene(state)


func _extract(directory: String) -> bool:
	var asset: String
	var checksum: String
	if OS.has_feature("macos") and OS.has_feature("arm64"):
		asset = "sculta-macos-aarch64.tar.gz"
		checksum = MAC_SHA256
	elif OS.has_feature("linux") and OS.has_feature("x86_64"):
		asset = "sculta-linux-x86_64-musl.tar.gz"
		checksum = LINUX_SHA256
	else:
		push_error("Sculta requires Apple Silicon or Linux x86_64.")
		return false
	var cache: String = OS.get_cache_dir().path_join("unseeing/sculta").path_join(VERSION)
	if DirAccess.make_dir_recursive_absolute(cache) != OK:
		return false
	var archive: String = cache.path_join(asset)
	if not FileAccess.file_exists(archive) or FileAccess.get_sha256(archive) != checksum:
		var url: String = RELEASE + VERSION + "/" + asset
		var download: String = directory.path_join(asset)
		if not _run("curl", ["-fsSL", "--max-time", "60", "--retry", "3", "-o", download, url]):
			return false
		if FileAccess.get_sha256(download) != checksum:
			push_error("Invalid SHA-256 for %s" % asset)
			return false
		if DirAccess.copy_absolute(download, archive) != OK:
			push_error("Cannot cache %s" % archive)
			return false
		archive = download
	return _run("tar", ["-xzf", archive, "-C", directory, "sculta"])


func _run(program: String, arguments: PackedStringArray) -> bool:
	var output: Array = []
	var status: int = OS.execute(program, arguments, output, true)
	for line: String in output:
		printraw(line)
	if status != 0:
		push_error("%s exited with code %d" % [program, status])
	return status == 0
