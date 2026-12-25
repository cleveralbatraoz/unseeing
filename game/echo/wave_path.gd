class_name WavePath
extends RefCounted

const SEGMENTS: int = 96


class Front:
	var center: Vector2
	var offset: float = INF
	var previous: Vector2
	var limits: Array[float] = []

	func _init(point: Vector2) -> void:
		center = point


var _walls: WallLayout
var _pulse: Pulse
var _fronts: Array[Front] = []
var _directions: Array[Vector3] = []


func _init(walls: WallLayout, pulse: Pulse) -> void:
	_walls = walls
	_pulse = pulse
	_trace_paths(Vector2(pulse.origin.x, pulse.origin.z))
	var axis: Vector3 = pulse.normal
	var across: Vector3 = Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD
	var tangent: Vector3 = axis.cross(across).normalized()
	for i: int in SEGMENTS:
		_directions.append(tangent.rotated(axis, TAU * i / SEGMENTS))
	var boxes: Array[AABB] = []
	for box: AABB in walls.interiors:
		if box.grow(pulse.reach).has_point(pulse.origin):
			boxes.append(box)
	for front: Front in _fronts:
		if front.offset > 0.0 and not is_equal_approx(absf(axis.y), 1.0):
			break
		_clip_ring(front, boxes)


func matches(pulse: Pulse) -> bool:
	return (
		pulse.origin == _pulse.origin
		and pulse.normal == _pulse.normal
		and pulse.reach == _pulse.reach
	)


func _trace_paths(origin: Vector2) -> void:
	var pending: Array[Front] = []
	for corner: Vector2 in _walls.corners:
		if corner != origin and origin.distance_to(corner) < _pulse.reach:
			pending.append(Front.new(corner))
	var current: Front = Front.new(origin)
	current.offset = 0.0
	while current:
		_fronts.append(current)
		var nearest: Front = null
		for corner: Front in pending:
			var cost: float = current.offset + current.center.distance_to(corner.center)
			if (
				cost < minf(corner.offset, _pulse.reach)
				and _walls.clear_path(current.center, corner.center)
			):
				corner.offset = cost
				corner.previous = current.center
			if corner.offset < _pulse.reach and (not nearest or corner.offset < nearest.offset):
				nearest = corner
		current = nearest
		if current:
			pending.erase(current)


func distance_to(point: Vector3) -> float:
	if point.distance_squared_to(_pulse.origin) > _pulse.reach * _pulse.reach:
		return INF
	var length: float = (
		Vector2(_distance(Vector2(point.x, point.z)), point.y - _pulse.origin.y).length()
	)
	return length if length <= _pulse.reach else INF


func distance_to_bounds(box: AABB) -> float:
	var nearest: Vector3 = _pulse.origin.clamp(box.position, box.end)
	if nearest.distance_to(_pulse.origin) > _pulse.reach:
		return INF
	var low: Vector2 = Vector2(box.position.x, box.position.z)
	var size: Vector2 = Vector2(box.size.x, box.size.z)
	var length: float = Vector2(_distance(low, size), nearest.y - _pulse.origin.y).length()
	return length if length <= _pulse.reach else INF


func _distance(low: Vector2, size: Vector2 = Vector2.ZERO) -> float:
	var best: float = INF
	for front: Front in _fronts:
		if front.offset >= best:
			break
		var point: Vector2 = front.center.clamp(low, low + size)
		var cost: float = front.offset + front.center.distance_to(point)
		if cost <= _pulse.reach and cost < best and _walls.clear_path(front.center, point):
			if front.offset == 0.0:
				return cost
			best = cost
	return best


func _clip_ring(front: Front, boxes: Array[AABB]) -> void:
	var limits: Array[float] = []
	for direction: Vector3 in _directions:
		limits.append(_limit(front, direction, boxes))
	for i: int in SEGMENTS:
		front.limits.append(minf(limits[i - 1], limits[i]))
	var axis: Vector3 = _pulse.normal
	if is_zero_approx(axis.y):
		return
	for corner: Vector2 in _walls.corners:
		if corner == front.center:
			continue
		var point: Vector3 = Vector3(corner.x - front.center.x, 0.0, corner.y - front.center.y)
		point.y = -point.dot(axis) / axis.y
		var angle: float = _directions[0].signed_angle_to(point, axis)
		var arc: int = posmod(ceili(angle * SEGMENTS / TAU), SEGMENTS)
		front.limits[arc] = minf(front.limits[arc], point.length())


func _limit(front: Front, direction: Vector3, boxes: Array[AABB]) -> float:
	var along: Vector2 = Vector2(direction.x, direction.z)
	if front.offset > 0.0 and _walls.clear_path(front.previous, front.center + along * 0.05):
		return 0.0
	var limit: float = _pulse.reach - front.offset
	var start: Vector3 = Vector3(front.center.x, _pulse.origin.y, front.center.y)
	if not is_zero_approx(direction.y) and not _walls.boxes.is_empty():
		var wall: AABB = _walls.boxes[0]
		var height: float = wall.end.y if direction.y > 0.0 else wall.position.y
		limit = clampf((height - start.y) / direction.y, 0.0, limit)
	var end: Vector3 = start + direction * limit
	for box: AABB in boxes:
		var hit: Variant = box.intersects_segment(start, end)
		if hit is Vector3:
			var contact: Vector3 = hit
			limit = minf(limit, start.distance_to(contact))
	if (
		front.offset == 0.0
		or _distance(front.center + along * limit) >= front.offset + limit - 0.001
	):
		return limit
	var low: float = 0.0
	while limit - low > 0.01:
		var middle: float = (low + limit) * 0.5
		if _distance(front.center + along * middle) < front.offset + middle - 0.001:
			limit = middle
		else:
			low = middle
	return low


func ring(radius: float) -> PackedVector3Array:
	var lines: Array[Vector3] = []
	for front: Front in _fronts:
		var local: float = radius - front.offset
		if local <= 0.0 or front.limits.is_empty():
			break
		var center: Vector3 = Vector3(front.center.x, _pulse.origin.y, front.center.y)
		for i: int in SEGMENTS:
			if local <= front.limits[i]:
				lines.append(center + _directions[i - 1] * local)
				lines.append(center + _directions[i] * local)
	return PackedVector3Array(lines)
