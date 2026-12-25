class_name Contours
extends Node3D

var parts: Dictionary[MeshInstance3D, int] = {}
var mobile: bool
var _energy: float = 0.0
var _live: Array[Silhouette] = []


func _init(root: Node3D) -> void:
	mobile = root.is_in_group(&"mobile")
	hide()


func distance_to(path: WavePath) -> float:
	var nearest: float = INF
	for part: MeshInstance3D in parts:
		var bounds: AABB = part.global_transform * part.get_aabb()
		nearest = minf(nearest, path.distance_to_bounds(bounds))
	return nearest


func light(strength: float) -> void:
	if _live.is_empty():
		for part: MeshInstance3D in parts:
			var outline: Silhouette = Silhouette.new(part, parts[part])
			_live.append(outline)
			add_child(outline)
	_energy = maxf(_energy, strength)
	show()


func advance(projections: Array[Transform3D], fade: float) -> void:
	if not visible:
		return
	if _energy <= 0.0:
		hide()
		return
	for outline: Silhouette in _live:
		outline.draw(projections, _energy)
	_energy -= fade
