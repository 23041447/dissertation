extends KinematicBody2D

# Movement velocity magnitude
export(int) var moveSpeed: int = 150
# Minimum threshold distance to maintain from the target
export(int) var minFollowDistance: int = 16
# Maximum number of positions to store for the AI's path history
export(int) var pathPointCount: int = 20
# Path to an external node used for rendering debug visuals
export(NodePath) var debugNodePath: NodePath = @""
# Required spatial gap between recorded path coordinates
export(int) var pathPointMinRecordDistance: int = 16

# Node references
onready var _visionArea: Area2D = get_node("VisionArea2D") as Area2D
onready var _labelName: Label = get_node("LabelName") as Label

# Internal state tracking
var _debugNode: Node2D = null
var _points: Array = []
var target: WeakRef = null


func _ready() -> void:
	# Initialize the debug node reference if a valid path was provided
	if not debugNodePath.is_empty():
		_debugNode = get_node(debugNodePath) as Node2D


func _unhandled_input(event: InputEvent) -> void:
	# Toggle the visibility of the name label when the specific input action is triggered
	if event.is_action_pressed("toggle_name"):
		_labelName.visible = not _labelName.visible


func _physics_process(delta: float) -> void:
	# Check if the weak reference holds a valid, active target
	var is_target_valid: bool = target != null and target.get_ref() != null
	
	if not is_target_valid:
		# Reset path history and clear debug visuals when the target is absent
		_points.clear()
		if _debugNode != null:
			_debugNode.path = []
		return
		
	var current_player: Node2D = target.get_ref() as Node2D
	var distance_to_target: float = global_position.distance_to(current_player.global_position)
	
	# Proceed with movement only if we are outside the minimum follow threshold
	if distance_to_target > minFollowDistance:
		var direction: Vector2 = _findMoveDirection(delta, current_player)
		var velocity: Vector2 = direction * moveSpeed
		# move_and_slide automatically applies delta internally
		velocity = move_and_slide(velocity)
		
	# Update debug drawing arrays if the debug node is assigned
	if _debugNode != null:
		_debugNode.path = _getPathPoints()
		_debugNode.rays = _getRayPoints()


func _on_ScanArea_body_entered(body: Node) -> void:
	# Assign the target as a weak reference if it belongs to the player group
	if body.is_in_group("player"):
		target = weakref(body)


func _on_ScanArea_body_exited(body: Node) -> void:
	# Trigger the callback for losing the target and clear the reference
	_onLostTarget()
	target = null


func _findMoveDirection(delta: float, target: Node2D) -> Vector2:
	# Calculate the normalized vector pointing towards the target's position
	# (delta is kept in the signature to strictly match the original function arguments)
	return global_position.direction_to(target.global_position)


func _onLostTarget() -> void:
	# Hook for custom logic when the tracking target is lost
	pass


func _getPathPoints() -> Array:
	var current_pos: Vector2 = global_position
	var needs_new_point: bool = false
	
	# Evaluate if we need to store a new coordinate based on distance or if the array is empty
	if _points.empty():
		needs_new_point = true
	else:
		var last_recorded_pos: Vector2 = _points.back()
		if current_pos.distance_to(last_recorded_pos) >= pathPointMinRecordDistance:
			needs_new_point = true
			
	# Store the coordinate if requirements are met
	if needs_new_point:
		_points.append(current_pos)
		
	# Ensure the path history does not exceed the maximum allowed count
	while _points.size() > pathPointCount:
		_points.pop_front()
		
	return _points


func _getRayPoints() -> Array:
	# Return an empty array for debug rays (can be overridden or implemented later)
	return []
