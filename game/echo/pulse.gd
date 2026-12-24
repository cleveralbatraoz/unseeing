class_name Pulse
extends RefCounted

const SPEED: float = 5.5

var sound: StringName
var origin: Vector3
var normal: Vector3
var reach: float
var strength: float


func _init(clip: StringName, point: Vector3, axis: Vector3, radius: float, gain: float) -> void:
	sound = clip
	origin = point
	normal = axis
	reach = radius
	strength = gain
