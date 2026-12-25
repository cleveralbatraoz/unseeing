class_name WallContours
extends RefCounted

const LENGTH: float = 0.20


class Span:
	var bounds: AABB
	var first: int
	var end: int


var lines: Array[Vector3] = []
var energy: Array[float] = []
var _spans: Array[Span] = []
var _near: Array[Vector3] = []
var _far: Array[Vector3] = []


func _init(layout: WallLayout) -> void:
	for i: int in range(0, layout.lines.size(), 2):
		var a: Vector3 = layout.lines[i]
		var b: Vector3 = layout.lines[i + 1]
		var count: int = ceili(a.distance_to(b) / LENGTH)
		var span: Span = Span.new()
		span.bounds = AABB(a, Vector3.ZERO).expand(b).expand(layout.opposite[i]).expand(
			layout.opposite[i + 1]
		)
		span.first = _near.size()
		span.end = span.first + count
		_spans.append(span)
		for j: int in count:
			lines.append(a.lerp(b, float(j) / count))
			lines.append(a.lerp(b, float(j + 1) / count))
			var t: float = (j + 0.5) / count
			_near.append(a.lerp(b, t))
			_far.append(layout.opposite[i].lerp(layout.opposite[i + 1], t))
			energy.append(0.0)


func arrivals(path: WavePath, pulse: Pulse) -> Dictionary[int, float]:
	var contacts: Dictionary[int, float] = {}
	for span: Span in _spans:
		if not span.bounds.grow(pulse.reach).has_point(pulse.origin):
			continue
		for i: int in range(span.first, span.end):
			var distance: float = path.distance_to(_near[i])
			if _near[i] != _far[i]:
				distance = minf(distance, path.distance_to(_far[i]))
			if distance < INF:
				contacts[i] = distance
	return contacts
