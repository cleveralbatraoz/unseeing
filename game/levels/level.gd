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


func _get_configuration_warnings() -> PackedStringArray:
	if not player or not spawn or not acoustics:
		return ["Assign the player, spawn and acoustics to this level."]
	return []


func _ready() -> void:
	if Engine.is_editor_hint() or not _get_configuration_warnings().is_empty():
		set_physics_process(false)
		return
	_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dark.albedo_color = Color.BLACK
	var faces: PackedVector3Array = PackedVector3Array()
	var walls: Array[MeshInstance3D] = []
	_collect(self, faces, walls)
	acoustics.set_walls(walls)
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


func _collect(root: Node, faces: PackedVector3Array, walls: Array[MeshInstance3D]) -> void:
	for child: Node in root.get_children():
		if child == player or child == acoustics:
			continue
		if child is MeshInstance3D:
			var part: MeshInstance3D = child as MeshInstance3D
			if part.mesh:
				part.material_override = _dark
				var object: Node3D = part
				while object.owner is Node3D and object.owner != self:
					object = object.owner as Node3D
				if part.is_in_group(&"wall"):
					walls.append(part)
				elif not part.is_in_group(&"slab"):
					acoustics.view.register(object, part)
				if not object.is_in_group(&"mobile"):
					var frame: Transform3D = (
						global_transform.affine_inverse() * part.global_transform
					)
					faces.append_array(frame * part.mesh.get_faces())
		_collect(child, faces, walls)


func _physics_process(_delta: float) -> void:
	if player.global_position.y < -3.0:
		player.global_transform = spawn.global_transform
		player.velocity = Vector3.ZERO
		player.tap()
