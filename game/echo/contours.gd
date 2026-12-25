class_name Contours
extends RefCounted

var target: MeshInstance3D
var lines: Array[Vector3]
var centers: Array[Vector3] = []
var energy: Array[float] = []


func _init(part: MeshInstance3D) -> void:
	target = part
	lines = edges(part.mesh, part.global_basis)
	for i: int in range(0, lines.size(), 2):
		centers.append((lines[i] + lines[i + 1]) * 0.5)
		energy.append(0.0)


static func edges(mesh: Mesh, basis: Basis) -> Array[Vector3]:
	var faces: PackedVector3Array = mesh.get_faces()
	var normals: Dictionary[Array, Vector3] = {}
	var result: Array[Vector3] = []
	for i: int in range(0, faces.size(), 3):
		var face: Vector3 = (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).normalized()
		for j: int in 3:
			var a: Vector3 = faces[i + j].snappedf(0.0001)
			var b: Vector3 = faces[i + (j + 1) % 3].snappedf(0.0001)
			var key: Array[Vector3] = [a if a < b else b, b if a < b else a]
			if not normals.has(key):
				normals[key] = face
			elif normals[key].dot(face) < 0.99:
				var count: int = ceili((basis * (b - a)).length() / 0.32)
				for k: int in count:
					result.append(a.lerp(b, float(k) / count))
					result.append(a.lerp(b, float(k + 1) / count))
	return result
