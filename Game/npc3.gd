extends KinematicBody2D

# --- State Machine Definition ---
enum State { PATROL, CHASE }
var current_state = State.PATROL # Default state is patrol

# --- Basic Parameters ---
var speed = 60 # Walking speed
var waypoints = [] 
var current_point_index = 0

# --- Chase and Vision Parameters ---
export(NodePath) var target_path # Specify chase target in inspector (e.g., player)
var chase_target: Node2D = null

export var detect_radius := 150.0 # Vision radius: how close to detect target
export var lose_radius := 250.0   # Lose radius: how far target runs to give up chase

# --- Radar Ray Parameters ---
export var raySize := 50     
export var rayCount := 24    

class Ray:
	var length := 0.0
	var dir := Vector2.ZERO
	var canMove := true
	var targetWeight := 0.0 
	var moveonWeight := 0.0 
	func _init(l: float, d: Vector2):
		self.length = l
		self.dir = d

var _rays := []              
var _currentRay : Ray = null 

func _ready():
	# 1. Get patrol waypoints
	var route_node = get_node("../PatrolRoute")
	if route_node:
		for point in route_node.get_children():
			waypoints.append(point.global_position)
			
	# 2. Get chase target
	if target_path:
		chase_target = get_node(target_path)
			
	# 3. Initialize radar rays
	var dir := Vector2.RIGHT
	for i in range(0, rayCount):
		var ray = Ray.new(raySize, dir.rotated(i * PI * 2.0 / rayCount))
		_rays.append(ray)
	_currentRay = _rays[0]

func _physics_process(delta):
	var target_pos = Vector2.ZERO
	
	# ==========================================
	# Core Logic 1: State machine and target point confirmation
	# ==========================================
	
	# [State: Patrol]
	if current_state == State.PATROL:
		# Check if target is seen?
		if _can_see_target():
			current_state = State.CHASE # Target found! Switch to chase state
			print("Target found! Starting chase!")
		else:
			# Continue patrol logic
			if waypoints.size() > 0:
				target_pos = waypoints[current_point_index]
				if global_position.distance_to(target_pos) < 5:
					current_point_index = (current_point_index + 1) % waypoints.size()
					target_pos = waypoints[current_point_index]

	# [State: Chase Target]
	if current_state == State.CHASE:
		# Check if target ran too far away or was deleted?
		if not is_instance_valid(chase_target) or global_position.distance_to(chase_target.global_position) > lose_radius:
			current_state = State.PATROL # Target lost, go back to patrol
			print("Target lost, returning to patrol...")
		else:
			# Keep eyes on target
			target_pos = chase_target.global_position

	# ==========================================
	# Core Logic 2: Radar obstacle avoidance and movement (keep as is)
	# ==========================================
	if target_pos != Vector2.ZERO:
		var target_dir = (target_pos - global_position).normalized()
		
		# Update rays and make decision
		_updateRays(delta, target_dir, _currentRay.dir)
		_findRayDirection()

		var move_dir = _currentRay.dir if _currentRay else Vector2.ZERO

		if move_dir != Vector2.ZERO:
			var velocity = move_dir * speed
			velocity = move_and_slide(velocity)
			
			if velocity.x > 0:
				$Sprite.flip_h = false
			elif velocity.x < 0:
				$Sprite.flip_h = true
				
	# Refresh radar line display
	update()

# --- Vision Detection: Check if target can be seen ---
func _can_see_target() -> bool:
	if not is_instance_valid(chase_target): return false
	
	# 1. Distance check: Is it within vision radius?
	if global_position.distance_to(chase_target.global_position) > detect_radius:
		return false
		
	# 2. Line of sight check: Is there a wall blocking? (Cannot see through walls)
	var space_state = get_world_2d().direct_space_state
	var ray_result = space_state.intersect_ray(global_position, chase_target.global_position, [self])
	
	# If the ray hits something, and it's exactly the target we are chasing, it means not blocked by a wall
	if ray_result and ray_result.collider == chase_target:
		return true
		
	return false

# --- Radar Ray Algorithm (Keep completely unchanged) ---
func _updateRays(delta: float, targetDir: Vector2, moveDir: Vector2) -> void:
	var state = get_world_2d().direct_space_state
	for ray in _rays:
		var collision = state.intersect_ray(global_position, global_position + ray.dir * ray.length, [self])
		if collision:
			ray.canMove = false 
		else:
			ray.canMove = !test_move(transform, ray.dir * speed * delta)
		ray.targetWeight = targetDir.dot(ray.dir)
		ray.moveonWeight = moveDir.dot(ray.dir)

func _findRayDirection() -> void:
	var raysSameSide := []  
	var raysOtherSide := [] 
	for ray in _rays:
		if ray.canMove and ray.dir.dot(_currentRay.dir) > 0:
			raysSameSide.append(ray)
		elif ray.canMove:
			raysOtherSide.append(ray)
	if _currentRay.canMove:
		for ray in raysSameSide:
			if ray.targetWeight >= _currentRay.targetWeight:
				_currentRay = ray
	else:
		var newRay = _currentRay
		if not raysSameSide.empty():
			newRay = raysSameSide[0]
			for ray in raysSameSide:
				if ray.moveonWeight > newRay.moveonWeight:
					newRay = ray
		elif not raysOtherSide.empty():
			newRay = raysOtherSide[0]
			for ray in raysOtherSide:
				if ray.targetWeight > newRay.targetWeight:
					newRay = ray
		_currentRay = newRay

# --- Draw radar lines and vision circles ---
func _draw():
	# 1. Draw vision range (hollow circle)
	# draw_arc parameters: center position, radius, start angle, end angle, polygon points (larger is rounder), color, line width
	
	# Draw "Detect Range" -> Cyan circle (Start chasing as soon as target enters this circle)
	draw_arc(Vector2.ZERO, detect_radius, 0, PI * 2.0, 64, Color(0, 1, 1, 0.6), 2.0)
	
	# Draw "Lose Range" -> Orange circle (Give up chase when target escapes this circle)
	draw_arc(Vector2.ZERO, lose_radius, 0, PI * 2.0, 64, Color(1, 0.5, 0, 0.3), 1.0)

	# 2. Original radar ray code
	if _rays.empty(): return
	for ray in _rays:
		var end_point = ray.dir * ray.length
		var color = Color.green 
		var line_width = 1.0
		if not ray.canMove:
			color = Color.red
		if ray == _currentRay:
			color = Color.yellow
			line_width = 2.0
		draw_line(Vector2.ZERO, end_point, color, line_width)
