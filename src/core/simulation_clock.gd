class_name SimulationClock
extends RefCounted

const FIXED_STEP_SECONDS: int = 60
const MAX_STEPS_PER_UPDATE: int = 64
const SPEED_MULTIPLIERS: Array[int] = [1, 2, 4, 8]

var speed_multiplier: int = 1
var paused: bool = true
var accumulated_real_seconds: float = 0.0


func set_paused(value: bool) -> void:
	if not value and speed_multiplier not in SPEED_MULTIPLIERS:
		speed_multiplier = 1
	paused = value


func toggle_pause() -> void:
	set_paused(not paused)


func is_paused() -> bool:
	return paused


func set_speed_multiplier(value: int) -> bool:
	if value not in SPEED_MULTIPLIERS:
		push_error("Unsupported strategic simulation speed: %d" % value)
		return false
	speed_multiplier = value
	paused = false
	return true


func get_speed_multiplier() -> int:
	return speed_multiplier


func get_fixed_step_seconds() -> int:
	return FIXED_STEP_SECONDS


func reset() -> void:
	accumulated_real_seconds = 0.0
	paused = true
	speed_multiplier = 1


func advance(real_delta_seconds: float) -> int:
	if paused or real_delta_seconds <= 0.0:
		return 0

	accumulated_real_seconds += real_delta_seconds * float(speed_multiplier)
	var step_count: int = int(floor(accumulated_real_seconds / float(FIXED_STEP_SECONDS)))
	if step_count == 0:
		return 0

	var processed_steps: int = mini(step_count, MAX_STEPS_PER_UPDATE)
	accumulated_real_seconds -= float(processed_steps * FIXED_STEP_SECONDS)
	return processed_steps
