@tool
extends EditorPlugin

var _importer: EditorSceneFormatImporter = preload("importer.gd").new()


func _enter_tree() -> void:
	add_scene_format_importer_plugin(_importer)


func _exit_tree() -> void:
	remove_scene_format_importer_plugin(_importer)
