class_name WallLayout
extends RefCounted

const PRECISION: float = 0.0001

var boxes: Array[AABB] = []
var interiors: Array[AABB] = []
var lines: PackedVector3Array = PackedVector3Array()
var opposite: PackedVector3Array = PackedVector3Array()
var corners: PackedVector2Array = PackedVector2Array()

var _turns: Dictionary[Vector3, Vector3] = {}
var _middle: float
var _half_height: Vector3


func _init(walls: Array[MeshInstance3D]) -> void:
	if walls.is_empty():
		return
	var xs: Array[float] = []
	var zs: Array[float] = []
	for wall: MeshInstance3D in walls:
		var bounds: AABB = wall.global_transform * wall.get_aabb()
		var low: Vector3 = bounds.position.snappedf(PRECISION)
		var high: Vector3 = bounds.end.snappedf(PRECISION)
		var box: AABB = AABB(low, high - low)
		boxes.append(box)
		interiors.append(box.grow(-PRECISION))
		for p: Vector3 in [low, high]:
			if not xs.has(p.x):
				xs.append(p.x)
			if not zs.has(p.z):
				zs.append(p.z)
	_middle = boxes[0].get_center().y
	_half_height = Vector3.UP * boxes[0].size.y * 0.5
	xs.sort()
	zs.sort()
	_trace(xs, zs, Vector3.RIGHT, Vector3.BACK)
	_trace(zs, xs, Vector3.BACK, Vector3.RIGHT)
	var convex: Array[Vector2] = []
	for point: Vector3 in _turns:
		var direction: Vector3 = _turns[point]
		if direction == Vector3.ZERO:
			continue
		if _inside(point + direction * PRECISION):
			convex.append(Vector2(point.x, point.z))
		else:
			direction = -direction
		_line(point - _half_height, point + _half_height, _other_corner(point, direction))
	corners = PackedVector2Array(convex)
	_turns.clear()


func clear_path(a: Vector2, b: Vector2) -> bool:
	var start: Vector3 = Vector3(a.x, _middle, a.y)
	var end: Vector3 = Vector3(b.x, _middle, b.y)
	for box: AABB in interiors:
		if box.intersects_segment(start, end) != null:
			return false
	return true


func _inside(point: Vector3) -> bool:
	for box: AABB in boxes:
		if box.has_point(point):
			return true
	return false


func _trace(stops: Array[float], rows: Array[float], along: Vector3, across: Vector3) -> void:
	for row: float in rows:
		var start: Vector3 = Vector3.ZERO
		var offset: float = INF
		for i: int in stops.size():
			var point: Vector3 = along * stops[i] + across * row + Vector3.UP * _middle
			var next: float = INF
			if i + 1 < stops.size():
				var midpoint: Vector3 = point + along * (stops[i + 1] - stops[i]) * 0.5
				next = _opposite_offset(midpoint, across)
			if is_equal_approx(next, offset):
				continue
			if offset != INF:
				_line(start - _half_height, point - _half_height, across * offset)
				_line(start + _half_height, point + _half_height, across * offset)
				_turns[start] = _turns.get(start, Vector3.ZERO) + along
				_turns[point] = _turns.get(point, Vector3.ZERO) - along
			offset = next
			start = point


func _opposite_offset(point: Vector3, axis: Vector3) -> float:
	var side: int = int(_inside(point + axis * PRECISION)) - int(_inside(point - axis * PRECISION))
	if side == 0:
		return INF
	var inner: Vector3 = point + axis * side * PRECISION
	for box: AABB in boxes:
		if not box.has_point(inner):
			continue
		var depth: float = box.size.dot(axis)
		if depth <= minf(box.size.x, box.size.z) and not _inside(inner + axis * side * depth):
			return side * depth
	return 0.0


func _other_corner(point: Vector3, inward: Vector3) -> Vector3:
	for box: AABB in boxes:
		if not box.grow(PRECISION).has_point(point):
			continue
		var step: Vector3 = inward * minf(box.size.x, box.size.z)
		for delta: Vector3 in [step * Vector3.RIGHT, step * Vector3.BACK, step]:
			var target: Vector3 = (point + delta).snappedf(PRECISION)
			if _turns.get(target, Vector3.ZERO) != Vector3.ZERO:
				return target - point
	return Vector3.ZERO


func _line(a: Vector3, b: Vector3, offset: Vector3) -> void:
	lines.append_array(PackedVector3Array([a, b]))
	opposite.append_array(PackedVector3Array([a + offset, b + offset]))
