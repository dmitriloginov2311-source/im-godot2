extends RigidBody3D
class_name AircraftController

@export_group("Engine")
@export var max_thrust: float = 120000.0
@export var throttle_response: float = 0.5

@export_group("Aerodynamics")
@export var lift_coefficient: float = 0.35
@export var drag_coefficient: float = 0.015
@export var induced_drag_factor: float = 0.05
@export var airbrake_drag: float = 0.08
@export var stall_angle_deg: float = 22.0

@export_group("Controls")
@export var pitch_power: float = 28000.0
@export var roll_power: float = 45000.0
@export var yaw_power: float = 12000.0
@export var control_speed_factor: float = 120.0

var throttle: float = 0.0
var airspeed: float = 0.0
var airspeed_kmh: float = 0.0
var altitude: float = 0.0
var aoa_deg: float = 0.0
var g_force: float = 1.0
var is_stalling: bool = false

var _prev_velocity: Vector3 = Vector3.ZERO

func _ready() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0, -0.5)

func _physics_process(delta: float) -> void:
	_handle_throttle(delta)
	_calculate_flight_data(delta)
	_apply_aerodynamics()
	_apply_control_surfaces()

func _handle_throttle(delta: float) -> void:
	if Input.is_action_pressed("throttle_up"):
		throttle = move_toward(throttle, 1.0, throttle_response * delta)
	elif Input.is_action_pressed("throttle_down"):
		throttle = move_toward(throttle, 0.0, throttle_response * delta)

func _calculate_flight_data(delta: float) -> void:
	altitude = global_position.y
	var local_vel: Vector3 = global_transform.basis.inverse() * linear_velocity
	airspeed = -local_vel.z
	airspeed_kmh = max(0.0, airspeed * 3.6)
	
	if airspeed > 5.0:
		aoa_deg = rad_to_deg(atan2(-local_vel.y, -local_vel.z))
	else:
		aoa_deg = 0.0
		
	is_stalling = abs(aoa_deg) > stall_angle_deg and airspeed > 15.0
	
	var accel: Vector3 = (linear_velocity - _prev_velocity) / max(delta, 0.0001)
	var local_accel: Vector3 = global_transform.basis.inverse() * (accel - get_gravity())
	g_force = local_accel.y / 9.81
	_prev_velocity = linear_velocity

func _apply_aerodynamics() -> void:
	var forward_dir: Vector3 = -global_transform.basis.z
	var up_dir: Vector3 = global_transform.basis.y
	
	var current_thrust: Vector3 = forward_dir * (throttle * max_thrust)
	apply_central_force(current_thrust)
	
	if linear_velocity.length() < 1.0:
		return
		
	var speed_sq: float = airspeed * abs(airspeed)
	var effective_aoa: float = clamp(aoa_deg, -stall_angle_deg, stall_angle_deg)
	var stall_multiplier: float = 0.35 if is_stalling else 1.0
	
	var lift_factor: float = lift_coefficient * (1.0 + effective_aoa * 0.08) * stall_multiplier
	var lift_force: Vector3 = up_dir * (speed_sq * lift_factor)
	apply_central_force(lift_force)
	
	var total_drag_coeff: float = drag_coefficient + (abs(effective_aoa) * 0.01 * induced_drag_factor)
	if Input.is_action_pressed("airbrake"):
		total_drag_coeff += airbrake_drag
		
	var drag_force: Vector3 = -linear_velocity.normalized() * (linear_velocity.length_squared() * total_drag_coeff)
	apply_central_force(drag_force)
	
	if airspeed > 15.0:
		var vel_dir: Vector3 = linear_velocity.normalized()
		var align_torque: Vector3 = forward_dir.cross(vel_dir) * (airspeed * 40.0)
		apply_torque(align_torque)

func _apply_control_surfaces() -> void:
	var authority: float = clamp(airspeed / control_speed_factor, 0.05, 1.2)
	if is_stalling:
		authority *= 0.4
		
	var pitch_input: float = Input.get_axis("pitch_down", "pitch_up")
	var roll_input: float = Input.get_axis("roll_right", "roll_left")
	var yaw_input: float = Input.get_axis("yaw_right", "yaw_left")
	
	var local_torque := Vector3(
		pitch_input * pitch_power * authority,
		yaw_input * yaw_power * authority,
		roll_input * roll_power * authority
	)
	
	apply_torque(global_transform.basis * local_torque)
