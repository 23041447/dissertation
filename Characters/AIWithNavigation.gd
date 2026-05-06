extends "res://Characters/AIBase.gd"

# Path to the Navigation2D node used for pathfinding
export(NodePath) var navigationNodePath: NodePath = @""

# Internal references and state
var _navigation: Navigation2D = null
var _path: PoolVector2Array = PoolVector2Array()


func _ready() -> void:
	# Validate the node path before attempting to fetch the Navigation2D node
	var has_valid_path: bool = not navigationNodePath.is_empty()
	
	if has_valid_path:
		_navigation = get_node(navigationNodePath) as Navigation2D


func _findMoveDirection(delta: float, target: Node2D) -> Vector2:
	# Return a zero vector immediately if navigation is unassigned
	if _navigation == null:
		return Vector2.ZERO
		
	# Calculate the full path from the current position to the target's position
	_path = _navigation.get_simple_path(position, target.position)
	
	var resulting_direction: Vector2 = Vector2.ZERO
	var path_length: int = _path.size()
	
	# Iterate through the generated path to find the first valid movement direction.
	# The first point might be the exact position of the AI, which would yield a zero vector.
	for index in range(path_length):
		var target_point: Vector2 = _path[index]
		var calculated_dir: Vector2 = position.direction_to(target_point)
		
		# Once a non-zero direction is found, adopt it and break the loop
		if calculated_dir != Vector2.ZERO:
			resulting_direction = calculated_dir
			break
			
	return resulting_direction


func _getPathPoints() -> Array:
	# Convert the PoolVector2Array into a standard Array for debug rendering
	var standard_array: Array = Array(_path)
	return standard_array


func _onLostTarget() -> void:
	# Clear the stored navigation path when the tracking target is lost
	_path = PoolVector2Array()


func _getRayPoints() -> Array:
	var debug_lines: Array = []
	var path_length: int = _path.size()
	
	# We need at least two points to draw a connecting line segment
	if path_length < 2:
		return debug_lines
		
	# Iterate through the path coordinates to build line segments for debugging
	for index in range(1, path_length):
		var previous_global_pos: Vector2 = _path[index - 1]
		var current_global_pos: Vector2 = _path[index]
		
		# Convert global coordinates to local space for rendering purposes
		var local_start: Vector2 = to_local(previous_global_pos)
		var local_end: Vector2 = to_local(current_global_pos)
		
		# Construct the dictionary containing ray data
		var ray_data: Dictionary = {
			"start": local_start,
			"end": local_end,
			"enabled": true,
			"collided": false
		}
		
		debug_lines.append(ray_data)
		
	return debug_lines
