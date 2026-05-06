extends KinematicBody2D

var speed = 200 # Walking speed
var waypoints = [] # Array to store all waypoint coordinates
var current_point_index = 0 # Current point index to go to

# --- Context-based steering (radar tentacles) parameters ---
export var raySize := 50     # Length of raycast detection (how long the tentacles are)
export var rayCount := 24    # Total number of rays (360 degrees sliced into 24 parts)

# Inner class: Data structure for a single ray (tentacle)
class Ray:
	var length := 0.0
	var dir := Vector2.ZERO
	var canMove := true
	var targetWeight := 0.0 # Attraction score pointing to the current waypoint
	var moveonWeight := 0.0 # Score to maintain current movement inertia
	
	func _init(l: float, d: Vector2):
		self.length = l
		self.dir = d

var _rays := []              # Array to store all tentacles
var _currentRay : Ray = null # The ray direction the AI currently decides to take

func _ready():
	# 1. Get route node and all waypoints (keep your original circling logic)
	var route_node = get_node("../PatrolRoute")
	if route_node:
		for point in route_node.get_children():
			waypoints.append(point.global_position)
			
	# 2. Initialize 24 radar tentacles, evenly distributed over 360 degrees
	var dir := Vector2.RIGHT
	for i in range(0, rayCount):
		var ray = Ray.new(raySize, dir.rotated(i * PI * 2.0 / rayCount))
		_rays.append(ray)
	# By default, select the 0th tentacle (pointing right)
	_currentRay = _rays[0]

func _physics_process(delta):
	# If no waypoints are set, standby
	if waypoints.size() == 0:
		return

	# Get current target waypoint
	var target_pos = waypoints[current_point_index]

	# Arrival detection: if distance is less than 5 pixels, it means "arrived at waypoint"
	if global_position.distance_to(target_pos) < 5:
		current_point_index += 1 # Prepare to go to the next point
		# If all points are visited, return to the 0th point and start over (circling)
		if current_point_index >= waypoints.size():
			current_point_index = 0 
		target_pos = waypoints[current_point_index]

	# --- Core: Use radar tentacles to calculate obstacle avoidance direction ---
	var vector_to_target = target_pos - global_position
	var target_dir = vector_to_target.normalized()
	
	# Step 1: Update collision status and scores of all tentacles
	_updateRays(delta, target_dir, _currentRay.dir)
	# Step 2: AI brain decision, pick the most perfect tentacle
	_findRayDirection()

	# Get the final decided movement direction
	var move_dir = _currentRay.dir if _currentRay else Vector2.ZERO

	# Movement and animation
	if move_dir != Vector2.ZERO:
		var velocity = move_dir * speed
		velocity = move_and_slide(velocity)
		
		# Turning animation
		if velocity.x > 0:
			$Sprite.flip_h = false
		elif velocity.x < 0:
			$Sprite.flip_h = true
	# [New line] Notify engine to redraw the screen (calls _draw function)
	update() 

# Update perception status and scoring of tentacles
func _updateRays(delta: float, targetDir: Vector2, moveDir: Vector2) -> void:
	var state = get_world_2d().direct_space_state
	for ray in _rays:
		# 1. Wall touch test: Cast a ray to detect if it hits static walls
		var collision = state.intersect_ray(global_position, global_position + ray.dir * ray.length, [self])
		if collision:
			ray.canMove = false # Hit a wall, path is blocked
		else:
			# 2. Physical anti-stuck test: Ray didn't hit a wall, test again with entity volume to see if it gets stuck
			ray.canMove = !test_move(transform, ray.dir * speed * delta)
			
		# 3. Target attraction scoring: How close is the direction this tentacle points to the waypoint? (Dot product)
		ray.targetWeight = targetDir.dot(ray.dir)
		# 4. Inertia scoring: How close is the direction this tentacle points to the monster's current running direction? (Dot product)
		ray.moveonWeight = moveDir.dot(ray.dir)

# AI brain decision: Pick the best movement direction
func _findRayDirection() -> void:
	var raysSameSide := []  # Forward vision: Collision-free tentacles with an angle <= 90 degrees to current move direction
	var raysOtherSide := [] # Backward vision: Collision-free tentacles with an angle > 90 degrees to current move direction
	
	# Categorize tentacles that didn't hit a wall
	for ray in _rays:
		if ray.canMove and ray.dir.dot(_currentRay.dir) > 0:
			raysSameSide.append(ray)
		elif ray.canMove:
			raysOtherSide.append(ray)
	
	# Scenario A: The path in front of the monster is clear (feels very safe)
	if _currentRay.canMove:
		# In forward vision, pick a tentacle that points most towards the "waypoint"
		for ray in raysSameSide:
			if ray.targetWeight >= _currentRay.targetWeight:
				_currentRay = ray
				
	# Scenario B: The monster finds a wall in front! (Must turn immediately)
	else:
		var newRay = _currentRay
		# Prioritize searching in forward vision, pick one that best matches current inertia (lets the monster smoothly "slide along the wall")
		if not raysSameSide.empty():
			newRay = raysSameSide[0]
			for ray in raysSameSide:
				if ray.moveonWeight > newRay.moveonWeight:
					newRay = ray
		# If it's all walls ahead (dead end), look back, pick one pointing most to target, and run out quickly
		elif not raysOtherSide.empty():
			newRay = raysOtherSide[0]
			for ray in raysOtherSide:
				if ray.targetWeight > newRay.targetWeight:
					newRay = ray
					
		_currentRay = newRay
			
# [New function] Draw radar rays (For Debugging)
func _draw():
	if _rays.empty():
		return
		
	for ray in _rays:
		# End point of the ray (local coordinates)
		var end_point = ray.dir * ray.length
		
		var color = Color.green # Default green, means path is clear
		var line_width = 1.0
		
		# If the ray hit a wall, draw it in red
		if not ray.canMove:
			color = Color.red
			
		# If this ray is the direction the AI currently decides to take, draw it bold yellow
		if ray == _currentRay:
			color = Color.yellow
			line_width = 2.0
			
		# Draw line: start point (0,0), end point, color, line width
		draw_line(Vector2.ZERO, end_point, color, line_width)
