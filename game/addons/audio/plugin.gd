@tool
extends EditorPlugin

const SoundPack = preload("pack.gd")


func _enter_tree() -> void:
	var status: Error = await SoundPack.install(self, _rescan)
	if status != OK:
		push_error("Cannot install sound effects: %s" % error_string(status))


func _rescan() -> void:
	var files: EditorFileSystem = EditorInterface.get_resource_filesystem()
	if files.is_scanning():
		await files.filesystem_changed
	files.scan()
