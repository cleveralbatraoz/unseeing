@tool
extends Node3D

@export var player: CanePlayer:
	set(value):
		player = value
		update_configuration_warnings()
@export var spawn: Marker3D:
	set(value):
		spawn = value
		update_configuration_warnings()
@export var acoustics: Acoustics:
	set(value):
		acoustics = value
		update_configuration_warnings()

var _dark: StandardMaterial3D = StandardMaterial3D.new()
var _demo: bool = false
var _until_tap: float = 0.0


func _get_configuration_warnings() -> PackedStringArray:
	if not player or not spawn or not acoustics:
		return ["Assign the player, spawn and acoustics to this level."]
	return []


func _ready() -> void:
	if Engine.is_editor_hint() or not _get_configuration_warnings().is_empty():
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dark.albedo_color = Color.BLACK
	var faces: PackedVector3Array = PackedVector3Array()
	_collect(self, faces)
	var body: StaticBody3D = StaticBody3D.new()
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	player.global_transform = spawn.global_transform
	player.eye.rotation.x = -0.28
	player.tap()
	if OS.has_feature("web"):
		_demo = str(JavaScriptBridge.eval("location.search")).contains("demo")


func _collect(root: Node, faces: PackedVector3Array, solid: bool = true) -> void:
	for child: Node in root.get_children():
		if child == player or child == acoustics:
			continue
		if child is MeshInstance3D:
			var part: MeshInstance3D = child as MeshInstance3D
			if part.mesh:
				part.material_override = _dark
				acoustics.view.register(part)
				if solid:
					var frame: Transform3D = (
						global_transform.affine_inverse() * part.global_transform
					)
					faces.append_array(frame * part.mesh.get_faces())
		_collect(child, faces, solid and not child.is_in_group(&"mobile"))


func _physics_process(delta: float) -> void:
	if player.global_position.y < -3.0:
		player.global_transform = spawn.global_transform
		player.velocity = Vector3.ZERO
		player.tap()
	if _demo:
		_until_tap -= delta
		if _until_tap <= 0.0:
			_until_tap = 2.8
			player.tap()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventKey:
		_demo = false
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: Key = (event as InputEventKey).physical_keycode
		var error: Error = OK
		match key:
			KEY_R:
				error = get_tree().reload_current_scene()
			KEY_1, KEY_2:
				var number: int = 1 if key == KEY_1 else 2
				error = get_tree().change_scene_to_file("res://levels/level_0%d.tscn" % number)
		if error != OK:
			push_error(error_string(error))
