class_name Silhouette
extends Node3D

const FIRST_POSE: int = 128
const MAX_POSES: int = 63
const LINE_WIDTH: float = 1.4
const OFFSETS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var energy: float
var decay: float = 1.0
var _parts: Array[MeshInstance3D] = []
var _copies: Array[MultiMesh] = []
var _mask: StandardMaterial3D = StandardMaterial3D.new()
var _ink: StandardMaterial3D = StandardMaterial3D.new()


func _init(parts: Array[MeshInstance3D], tag: int, snapshot: bool) -> void:
	_mask.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mask.albedo_color = Color.BLACK
	_mask.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_mask.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	_mask.stencil_reference = tag
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_ink.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
	_ink.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_NOT_EQUAL
	_ink.stencil_reference = tag
	if snapshot:
		_mask.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mask.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var pose: MeshInstance3D = _capture(parts)
		add_child(pose)
		_parts.append(pose)
	else:
		_parts = parts
	for part: MeshInstance3D in _parts:
		part.material_override = _mask
		var copies: MultiMesh = MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.mesh = part.mesh
		copies.instance_count = OFFSETS.size()
		_copies.append(copies)
		var outline: MultiMeshInstance3D = MultiMeshInstance3D.new()
		outline.multimesh = copies
		outline.material_override = _ink
		outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(outline)


static func _capture(parts: Array[MeshInstance3D]) -> MeshInstance3D:
	var vertices: PackedVector3Array = PackedVector3Array()
	for part: MeshInstance3D in parts:
		vertices.append_array(part.global_transform * part.mesh.get_faces())
	var arrays: Array = []
	if arrays.resize(Mesh.ARRAY_MAX) != OK:
		return null
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var geometry: ArrayMesh = ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var pose: MeshInstance3D = MeshInstance3D.new()
	pose.mesh = geometry
	return pose


static func projections(camera: Camera3D) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var eye: Transform3D = camera.global_transform
	var height: float = camera.get_viewport().get_visible_rect().size.y
	var pixel: float = 2.0 * tan(deg_to_rad(camera.fov) * 0.5) / height
	for offset: Vector2 in OFFSETS:
		var shift: Transform3D = Transform3D.IDENTITY
		shift.basis.z -= Vector3(offset.x, offset.y, 0.0) * pixel * LINE_WIDTH
		shift.basis = shift.basis.scaled(Vector3.ONE * 0.997)
		transforms.append(eye * shift * eye.inverse())
	return transforms


func order_pose(index: int) -> void:
	_mask.stencil_reference = FIRST_POSE + index
	_ink.stencil_reference = FIRST_POSE + index
	_mask.render_priority = index * 2 + 1
	_ink.render_priority = _mask.render_priority + 1


func draw(projections_for_camera: Array[Transform3D]) -> void:
	_ink.albedo_color = Color(energy, energy, energy)
	for i: int in _parts.size():
		var frame: Transform3D = _parts[i].global_transform
		for j: int in projections_for_camera.size():
			_copies[i].set_instance_transform(j, projections_for_camera[j] * frame)
