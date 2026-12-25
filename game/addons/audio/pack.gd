@tool
extends SceneTree

const VERSION: String = "1.0.0"
const SHA256: String = "c48bd5dd5ad0f7571e7657bb5c824f14031fc81913b54a54c5e4d23e00d895ba"
const URL: String = (
	"https://github.com/cleveralbatraoz/unseeing/releases/download/"
	+ "audio-v%s/unseeing-audio.zip"
)
const ARCHIVE: String = "res://audio/.unseeing-audio.zip"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var result: Error = await install(root)
	if result != OK:
		push_error("Cannot install sound effects %s: %s" % [VERSION, error_string(result)])
	quit(result)


static func install(parent: Node, on_change: Callable = Callable()) -> Error:
	var directory: Error = DirAccess.make_dir_recursive_absolute(ARCHIVE.get_base_dir())
	if directory != OK:
		return directory
	if not FileAccess.file_exists(ARCHIVE) or FileAccess.get_sha256(ARCHIVE) != SHA256:
		var result: Error = await _download(parent)
		if result != OK:
			return result
	var pack: ZIPReader = ZIPReader.new()
	var status: Error = pack.open(ARCHIVE)
	if status != OK:
		return status
	var extracted: Error = _extract(pack, on_change)
	var closed: Error = pack.close()
	return extracted if extracted != OK else closed


static func _extract(pack: ZIPReader, on_change: Callable) -> Error:
	var changed: bool = false
	for entry: String in pack.get_files():
		if entry.get_base_dir() != "audio" or entry.get_extension() != "wav":
			return ERR_INVALID_DATA
		var path: String = "res://" + entry
		var data: PackedByteArray = pack.read_file(entry)
		if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == data:
			continue
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if not file:
			return FileAccess.get_open_error()
		if not file.store_buffer(data):
			return ERR_FILE_CANT_WRITE
		changed = true
	if changed and on_change.is_valid():
		on_change.call_deferred()
	return OK


static func _download(parent: Node) -> Error:
	var request: HTTPRequest = HTTPRequest.new()
	request.timeout = 30.0
	request.download_file = ARCHIVE
	parent.add_child(request)
	var status: Error = request.request(URL % VERSION)
	if status == OK:
		var response: Array = await request.request_completed
		if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
			status = ERR_CANT_CONNECT
		elif FileAccess.get_sha256(ARCHIVE) != SHA256:
			status = ERR_FILE_CORRUPT
	request.queue_free()
	return status
