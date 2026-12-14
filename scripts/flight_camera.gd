extends Node3D
class_name FlightCamera

@export var aircraft_path: NodePath
@export var follow_smoothness: float = 12.0
@export var rotation_smoothness: float = 8.0
@export var base_fov: float = 72.0
@export var max_fov: float = 95.0
@export var max_speed_for_fov: float = 300.0
@export var shake_intensity: float = 0.03

@onready var camera: Camera3D = $Camera3D
var _aircraft: AircraftController
var _camera_offset: Vector3

func _ready() -> void:
	if aircraft_path:
		_aircraft = get_node(aircraft_path) as AircraftController
	elif get_parent() is AircraftController:
		_aircraft = get_parent() as AircraftController
		
	if _aircraft:
		_camera_offset = position
		top_level = true
		global_position = _aircraft.global_transform * _camera_offset
		global_basis = _aircraft.global_basis

func _physics_process(delta: float) -> void:
	if not _aircraft:
		return
		
	var target_pos: Vector3 = _aircraft.global_transform * _camera_offset
	global_position = global_position.lerp(target_pos, follow_smoothness * delta)
	
	var target_quat: Quaternion = _aircraft.global_basis.get_rotation_quaternion()
	var current_quat: Quaternion = global_basis.get_rotation_quaternion()
	global_basis = Basis(current_quat.slerp(target_quat, rotation_smoothness * delta))
	
	var speed_ratio: float = clamp(_aircraft.airspeed / max_speed_for_fov, 0.0, 1.0)
	camera.fov = lerp(camera.fov, lerp(base_fov, max_fov, speed_ratio), 5.0 * delta)
	
	var shake: float = 0.0
	if _aircraft.is_stalling:
		shake = shake_intensity * 2.5
	elif _aircraft.throttle > 0.8 and _aircraft.airspeed > 50.0:
		shake = shake_intensity * speed_ratio
		
	if shake > 0.0:
		camera.h_offset = randf_range(-shake, shake)
		camera.v_offset = randf_range(-shake, shake)
	else:
		camera.h_offset = lerp(camera.h_offset, 0.0, 10.0 * delta)
		camera.v_offset = lerp(camera.v_offset, 0.0, 10.0 * delta)
