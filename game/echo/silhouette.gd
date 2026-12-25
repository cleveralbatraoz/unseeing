class_name Silhouette
extends Node3D

const PASSES_PER_PART: int = 3
const PRIORITIES: int = Material.RENDER_PRIORITY_MAX - Material.RENDER_PRIORITY_MIN + 1
const SLOTS: int = floori(float(PRIORITIES) / PASSES_PER_PART)
const LINE_WIDTH: float = 1.4
const OFFSETS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var _mask: StandardMaterial3D
var _part: MeshInstance3D
var _instances: MultiMesh
var _skinned: Array[MeshInstance3D] = []
var _ink: StandardMaterial3D = StandardMaterial3D.new()
var _last_frame: Transform3D
var _last_projections: Array[Transform3D] = []


static func _stamp(tag: int, priority: int) -> StandardMaterial3D:
	var mask: StandardMaterial3D = StandardMaterial3D.new()
	mask.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mask.albedo_color = Color.BLACK
	mask.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mask.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mask.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	mask.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	mask.stencil_reference = tag
	mask.render_priority = priority
	return mask


func _init(part: MeshInstance3D, slot: int) -> void:
	_part = part
	var tag: int = 1 + floori(float(slot) / SLOTS)
	var priority: int = Material.RENDER_PRIORITY_MIN + (slot % SLOTS) * PASSES_PER_PART
	_mask = _stamp(tag, priority)
	_mask.next_pass = _stamp(0, priority + 2)
	_ink.render_priority = priority + 1
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_ink.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
	_ink.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_NOT_EQUAL
	_ink.stencil_reference = tag


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_instance_valid(_part):
		_part.material_overlay = _mask if is_visible_in_tree() else null


func _ready() -> void:
	var skeleton: Skeleton3D = _part.get_node_or_null(_part.skeleton) as Skeleton3D
	if _part.skin and skeleton:
		for i: int in OFFSETS.size():
			var copy: MeshInstance3D = MeshInstance3D.new()
			copy.mesh = _part.mesh
			copy.skin = _part.skin
			copy.material_override = _ink
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(copy)
			copy.skeleton = copy.get_path_to(skeleton)
			_skinned.append(copy)
		return
	_instances = MultiMesh.new()
	_instances.transform_format = MultiMesh.TRANSFORM_3D
	_instances.mesh = _part.mesh
	_instances.instance_count = OFFSETS.size()
	var outline: MultiMeshInstance3D = MultiMeshInstance3D.new()
	outline.multimesh = _instances
	outline.material_override = _ink
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outline)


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


func draw(projections_for_camera: Array[Transform3D], energy: float) -> void:
	_ink.albedo_color = Color(energy, energy, energy)
	var frame: Transform3D = _part.global_transform
	if frame == _last_frame and projections_for_camera == _last_projections:
		return
	_last_frame = frame
	_last_projections = projections_for_camera
	for i: int in projections_for_camera.size():
		var shifted: Transform3D = projections_for_camera[i] * frame
		if _instances:
			_instances.set_instance_transform(i, shifted)
		else:
			_skinned[i].transform = shifted
