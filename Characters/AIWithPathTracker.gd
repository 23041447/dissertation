extends "res://Characters/AIBase.gd"

# Time interval in seconds between recording the target's position
export(float, 0.0, 10.0) var recordTimeInterval: float = 0.1
# Maximum number of historical position points to store
export(int, 1, 100) var maxTargetPositionRecords: int = 8
# Minimum required spatial distance from the last recorded point to store a new one
export(float, 0.0, 100.0) var minDistanceToRecord: float = 1.0

# RayCast2D references for checking line of sight and movement validity
onready var _raycastTarget: RayCast2D = get_node("RayCastTarget") as RayCast2D
onready var _raycastStatic: RayCast2D = get_node("RayCastStatic") as RayCast2D
# Timer used to manage the frequency of recording the target's position
onready var _trackTimer: Timer = get_node("TrackTimer") as Timer

# Array to hold the historical global positions of the target
var _trackPoints: Array = []
# Reference to the current node being tracked
var _trackTarget: Node2D = null


func _ready() -> void:
	# Configure the timer's interval based on the exported variable
	_trackTimer.wait_time = recordTimeInterval


func _findMoveDirection(delta: float, target: Node2D) -> Vector2:
	# Keep a local reference to the target for the timer callback
	_trackTarget = target
	
	# Ensure the tracking timer is actively running while following a target
	if _trackTimer.is_stopped():
		_trackTimer.start()
		
	var current_position: Vector2 = global_position
	var target_position: Vector2 = target.global_position
	var primary_direction: Vector2 = target_position - current_position
	
	# Configure the direct line-of-sight raycast towards the target
	_raycastTarget.cast_to = primary_direction
	_raycastTarget.force_raycast_update()
	
	# Determine if the direct path to the target is obstructed by an obstacle
	var is_ray_obstructed: bool = _raycastTarget.is_colliding() and _raycastTarget.get_collider() != target
	
	# Check if the kinematic body would physically collide if it moved in the primary direction
	var test_velocity: Vector2 = primary_direction.normalized() * moveSpeed * delta
	var is_movement_blocked: bool = test_move(transform, test_velocity)
	
	# If the direct path is blocked visually or physically, evaluate alternative historical paths
	if is_ray_obstructed or is_movement_blocked:
		for historical_point in _trackPoints:
			var point_vector: Vector2 = historical_point as Vector2
			var alternative_direction: Vector2 = point_vector - current_position
			
			# Configure the secondary raycast to check the path to the historical point
			_raycastStatic.cast_to = alternative_direction
			_raycastStatic.force_raycast_update()
			
			var is_static_ray_clear: bool = not _raycastStatic.is_colliding()
			
			# Check if the kinematic body can physically move towards the historical point
			var static_test_velocity: Vector2 = alternative_direction.normalized() * moveSpeed * delta
			var is_static_movement_clear: bool = not test_move(transform, static_test_velocity)
			
			# If a clear alternative path is found, adopt it as the new movement direction and stop searching
			if is_static_ray_clear and is_static_movement_clear:
				primary_direction = alternative_direction
				break
				
	return primary_direction.normalized()


func _onLostTarget() -> void:
	# Halt tracking processes when the target is no longer actively followed
	_trackTimer.stop()
	_trackTarget = null


func _getPathPoints() -> Array:
	# Return the recorded historical positions for debug rendering
	return _trackPoints


func _getRayPoints() -> Array:
	# Provide the raycast nodes to the debug drawer
	var active_raycasts: Array = [_raycastTarget, _raycastStatic]
	return active_raycasts


func _on_TrackTimer_timeout() -> void:
	# Validate the target reference before attempting to record its position
	var is_target_invalid: bool = _trackTarget == null or not is_instance_valid(_trackTarget)
	if is_target_invalid:
		return
		
	var current_target_pos: Vector2 = _trackTarget.global_position
	
	# Verify that the target has moved far enough from the last recorded point
	if not _trackPoints.empty():
		var most_recent_point: Vector2 = _trackPoints.front()
		var distance_from_last_record: float = current_target_pos.distance_to(most_recent_point)
		
		if distance_from_last_record <= minDistanceToRecord:
			return
			
	# Maintain the array size within the maximum allowed limit
	while _trackPoints.size() >= maxTargetPositionRecords:
		_trackPoints.pop_back()
		
	# Insert the newly validated position at the beginning of the history array
	_trackPoints.push_front(current_target_pos)
