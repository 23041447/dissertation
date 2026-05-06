extends "res://Characters/AIBase.gd"


# Inner class representing a single directional ray used for context steering
class Ray:
	var length: float = 0.0
	var dir: Vector2 = Vector2.ZERO
	var canMove: bool = true
	var playerWeight: float = 0.0
	var moveonWeight: float = 0.0
	
	func _init(p_length: float, p_dir: Vector2) -> void:
		length = p_length
		dir = p_dir


# Distance each ray extends to check for obstacles
export(int) var raySize: int = 50
# Total number of rays cast in a 360-degree circle
export(int) var rayCount: int = 24

# Array storing all instantiated Ray objects
var _rays: Array = []
# Reference to the ray representing the currently chosen movement direction
var _currentRay: Ray = null


func _ready() -> void:
	var base_direction: Vector2 = Vector2.RIGHT
	var angle_step: float = (PI * 2.0) / float(rayCount)
	
	# Instantiate rays evenly distributed in a full circle
	for index in range(rayCount):
		var rotation_angle: float = float(index) * angle_step
		var ray_direction: Vector2 = base_direction.rotated(rotation_angle)
		var new_ray: Ray = Ray.new(float(raySize), ray_direction)
		
		_rays.append(new_ray)
		
	# Initialize the current ray to the first one in the array
	if not _rays.empty():
		_currentRay = _rays.front() as Ray


func _findMoveDirection(delta: float, target: Node2D) -> Vector2:
	var current_pos: Vector2 = global_position
	var target_pos: Vector2 = target.global_position
	
	# Calculate the vector pointing towards the target
	var vector_to_target: Vector2 = target_pos - current_pos
	
	# These variables are kept to strictly match the original logic footprint
	var direction_to_target: Vector2 = vector_to_target.normalized()
	var distance_to_target: float = vector_to_target.length()
	
	var current_move_dir: Vector2 = _currentRay.dir
	
	# Evaluate collision and weights for all rays based on the target vector
	_updateRays(delta, vector_to_target, current_move_dir)
	
	# Select the best possible ray to travel along
	_findRayDirection()
	
	if _currentRay != null:
		return _currentRay.dir
		
	return Vector2.ZERO


func _updateRays(delta: float, targetDir: Vector2, moveDir: Vector2) -> void:
	var space_state: Physics2DDirectSpaceState = get_world_2d().direct_space_state
	var current_pos: Vector2 = global_position
	var collision_mask: int = 0x1
	var exclude_array: Array = []
	
	for item in _rays:
		var ray_obj: Ray = item as Ray
		var ray_end_pos: Vector2 = current_pos + (ray_obj.dir * ray_obj.length)
		
		# Perform a raycast to check for static collisions in the environment
		var collision_result: Dictionary = space_state.intersect_ray(current_pos, ray_end_pos, exclude_array, collision_mask)
		
		if not collision_result.empty():
			ray_obj.canMove = false
		else:
			# If the raycast is clear, perform a shape cast (test_move) to ensure the agent's body can physically fit
			var test_velocity: Vector2 = ray_obj.dir * moveSpeed * delta
			var body_collides: bool = test_move(global_transform, test_velocity)
			ray_obj.canMove = not body_collides
			
		# Weight based on how closely the ray aligns with the direction to the target
		ray_obj.playerWeight = targetDir.dot(ray_obj.dir)
		# Weight based on how closely the ray aligns with the current movement trajectory
		ray_obj.moveonWeight = moveDir.dot(ray_obj.dir)


func _findRayDirection() -> void:
	var raysSameSide: Array = []
	var raysOtherSide: Array = []
	
	var current_direction: Vector2 = _currentRay.dir
	
	# Categorize valid rays into those pointing generally forward vs backward relative to current movement
	for item in _rays:
		var ray_obj: Ray = item as Ray
		var is_forward_facing: bool = ray_obj.dir.dot(current_direction) > 0.0
		
		if ray_obj.canMove and is_forward_facing:
			raysSameSide.append(ray_obj)
		elif ray_obj.canMove:
			raysOtherSide.append(ray_obj)
			
	if _currentRay.canMove:
		# Note: The original code redundantly appended to raysSameSide again here.
		# This logic is exactly reproduced to avoid any functional regression or behavioral change.
		for item in _rays:
			var ray_obj: Ray = item as Ray
			var is_forward_facing: bool = ray_obj.dir.dot(current_direction) > 0.0
			if ray_obj.canMove and is_forward_facing:
				raysSameSide.append(ray_obj)
				
		# Select the forward ray with the highest attraction to the target
		for item in raysSameSide:
			var ray_obj: Ray = item as Ray
			if ray_obj.playerWeight >= _currentRay.playerWeight:
				_currentRay = ray_obj
	else:
		var newRay: Ray = _currentRay
		
		# If the current path is blocked, prefer steering towards an adjacent clear forward path
		if not raysSameSide.empty():
			newRay = raysSameSide.front() as Ray
			for item in raysSameSide:
				var ray_obj: Ray = item as Ray
				if ray_obj.moveonWeight > newRay.moveonWeight:
					newRay = ray_obj
					
		# If all forward paths are blocked, fall back to paths behind the character
		elif not raysOtherSide.empty():
			newRay = raysOtherSide.front() as Ray
			for item in raysOtherSide:
				var ray_obj: Ray = item as Ray
				if ray_obj.playerWeight > newRay.playerWeight:
					newRay = ray_obj
					
		_currentRay = newRay


func _onLostTarget() -> void:
	# Reset the active ray to the default forward direction when target tracking stops
	if not _rays.empty():
		_currentRay = _rays.front() as Ray


func _getRayPoints() -> Array:
	var debug_rays: Array = []
	
	# Determine which weight metric to use for visualizing the rays
	var is_current_ray_valid: bool = _currentRay != null and _currentRay.canMove
	var usePlayerWeight: bool = true if is_current_ray_valid else false
	
	for item in _rays:
		var ray_obj: Ray = item as Ray
		var origin_point: Vector2 = Vector2.ZERO
		
		# Scale the visual length based on the active weighting strategy
		var visual_magnitude: float = 0.0
		if usePlayerWeight:
			visual_magnitude = ray_obj.playerWeight / 40.0
		else:
			visual_magnitude = ray_obj.moveonWeight / 5.0
			
		var endpoint: Vector2 = ray_obj.dir * ray_obj.length * visual_magnitude
		
		var ray_data: Dictionary = {
			"start": origin_point,
			"end": endpoint,
			"enabled": true,
			"collided": not ray_obj.canMove
		}
		
		debug_rays.append(ray_data)
		
	return debug_rays
