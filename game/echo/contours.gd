class_name Contours
extends RefCounted

var parts: Array[MeshInstance3D] = []
var mobile: bool
var _tag: int
var _live: Silhouette


func _init(root: Node3D, tag: int) -> void:
	mobile = root.is_in_group(&"mobile")
	_tag = tag


func distance_to(path: WavePath) -> float:
	var nearest: float = INF
	for part: MeshInstance3D in parts:
		var bounds: AABB = part.global_transform * part.get_aabb()
		nearest = minf(nearest, path.distance_to_bounds(bounds))
	return nearest


func light(view: Node3D, strength: float) -> void:
	if not _live:
		_live = Silhouette.new(parts, _tag, false)
		view.add_child(_live)
	_live.energy = maxf(_live.energy, strength)
	_live.show()


func advance(projections: Array[Transform3D], fade: float) -> void:
	if not _live or not _live.visible:
		return
	if _live.energy <= 0.0:
		_live.hide()
		return
	_live.draw(projections)
	_live.energy -= fade
