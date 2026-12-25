@tool
extends EditorScenePostImport


func _post_import(scene: Node) -> Object:
	var rig: CatRig = CatRig.new()
	rig.name = scene.name
	_joint(rig, CatRig.Joint.HIPS, Vector3(0, 0.21, 0.14))
	_joint(rig, CatRig.Joint.CHEST, Vector3(0, 0.21, -0.13))
	_joint(rig, CatRig.Joint.HEAD, Vector3(0, 0.27, -0.19), CatRig.Joint.CHEST)
	_joint(rig, CatRig.Joint.LEFT_EAR, Vector3(-0.08, 0.37, -0.22), CatRig.Joint.HEAD)
	_joint(rig, CatRig.Joint.RIGHT_EAR, Vector3(0.08, 0.37, -0.22), CatRig.Joint.HEAD)
	_joint(rig, CatRig.Joint.TAIL, Vector3(0, 0.26, 0.22), CatRig.Joint.HIPS)
	_joint(rig, CatRig.Joint.CURL, Vector3(0, 0.39, 0.34), CatRig.Joint.TAIL)
	_joint(rig, CatRig.Joint.TIP, Vector3(0, 0.535, 0.285), CatRig.Joint.CURL)
	_joint(rig, CatRig.Joint.LEFT_ELBOW, Vector3(-0.054, 0.107, -0.132))
	_joint(rig, CatRig.Joint.LEFT_FRONT, Vector3(-0.052, 0.03, -0.15))
	_joint(rig, CatRig.Joint.RIGHT_ELBOW, Vector3(0.054, 0.107, -0.132))
	_joint(rig, CatRig.Joint.RIGHT_FRONT, Vector3(0.052, 0.03, -0.15))
	_joint(rig, CatRig.Joint.LEFT_HOCK, Vector3(-0.059, 0.088, 0.18))
	_joint(rig, CatRig.Joint.LEFT_BACK, Vector3(-0.058, 0.03, 0.146))
	_joint(rig, CatRig.Joint.RIGHT_HOCK, Vector3(0.059, 0.088, 0.18))
	_joint(rig, CatRig.Joint.RIGHT_BACK, Vector3(0.058, 0.03, 0.146))
	rig.reset_bone_poses()
	var body: MeshInstance3D = scene.get_child(0) as MeshInstance3D
	body.owner = null
	body.reparent(rig, false)
	body.owner = rig
	body.skeleton = body.get_path_to(rig)
	body.mesh = _bind(body.mesh)
	body.skin = rig.create_skin_from_rest_transforms()
	scene.free()
	return rig


func _joint(rig: CatRig, joint: CatRig.Joint, pivot: Vector3, parent: int = -1) -> void:
	var index: int = rig.add_bone(str(CatRig.Joint.keys()[joint]))
	if parent >= 0:
		rig.set_bone_parent(index, parent)
		pivot -= rig.get_bone_global_rest(parent).origin
	rig.set_bone_rest(index, Transform3D(Basis.IDENTITY, pivot))


func _bind(mesh: Mesh) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	if joints.resize(vertices.size() * 4) != OK or weights.resize(vertices.size() * 4) != OK:
		return null
	for vertex: int in vertices.size():
		var influences: Dictionary[int, float] = _weights(vertices[vertex])
		var offset: int = vertex * 4
		for index: int in influences:
			joints[offset] = index
			weights[offset] = influences[index]
			offset += 1
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var skin_mesh: ArrayMesh = ArrayMesh.new()
	skin_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return skin_mesh


func _weights(p: Vector3) -> Dictionary[int, float]:
	var left: bool = p.x < 0.0
	if p.z > 0.16 and p.y > 0.2:
		var tail: float = smoothstep(0.224, 0.286, p.z + maxf(p.y - 0.30, 0.0))
		var curl: float = smoothstep(0.32, 0.46, p.y)
		var tip: float = curl * smoothstep(0.175, 0.285, p.y - p.z)
		return {
			CatRig.Joint.HIPS: 1.0 - tail,
			CatRig.Joint.TAIL: tail * (1.0 - curl),
			CatRig.Joint.CURL: tail * (curl - tip),
			CatRig.Joint.TIP: tail * tip
		}
	if p.z < -0.065 and p.y > 0.18:
		var head: float = smoothstep(0.132, 0.235, -p.z + (p.y - 0.27) * 0.56)
		var ear: float = smoothstep(0.35, 0.423, p.y) * smoothstep(0.04, 0.1, absf(p.x))
		var side: int = CatRig.Joint.LEFT_EAR if left else CatRig.Joint.RIGHT_EAR
		return {
			CatRig.Joint.CHEST: 1.0 - head, CatRig.Joint.HEAD: head * (1.0 - ear), side: head * ear
		}
	var chest: float = 1.0 - smoothstep(-0.085, 0.085, p.z)
	var front: bool = p.z < 0.0
	var bend: int = CatRig.Joint.LEFT_ELBOW if front else CatRig.Joint.LEFT_HOCK
	if not left:
		bend += 2
	var leg: float = 1.0 - smoothstep(0.071, 0.197, p.y)
	leg *= smoothstep(0.028, 0.087, absf(p.z)) * smoothstep(0.0, 0.016, absf(p.x))
	var paw: float = 1.0 - smoothstep(0.036, 0.082, p.y)
	return {
		CatRig.Joint.HIPS: (1.0 - chest) * (1.0 - leg),
		CatRig.Joint.CHEST: chest * (1.0 - leg),
		bend: leg * (1.0 - paw),
		bend + 1: leg * paw
	}
