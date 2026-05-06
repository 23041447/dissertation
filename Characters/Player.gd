extends KinematicBody2D


export var moveSpeed := 200
export var fastMoveSpeed := 300

onready var _animationPlayer := $AnimationPlayer as AnimationPlayer

var _velocity := Vector2.ZERO


func _physics_process(delta: float) -> void:
	var dirX := int(Input.is_action_pressed('move_right')) - int(Input.is_action_pressed('move_left'))
	var dirY := int(Input.is_action_pressed('move_down')) - int(Input.is_action_pressed('move_up'))
	
	# --- 1. Handle horizontal flip (mainly affects horizontal movement and idle) ---
	if dirX != 0:
		var is_left = (dirX < 0)
		$SpriteMove.flip_h = is_left
		$SpriteIdle.flip_h = is_left
		$SpriteUp.flip_h = is_left   # Add this if you want left/right separation when moving up
		$SpriteDown.flip_h = is_left # Same for moving down

	# --- 2. State switching and logic execution ---
	
	# A. Completely idle
	if dirX == 0 && dirY == 0:
		_show_sprite($SpriteIdle)
		$SpriteIdle.play("idle")
		return # Skip movement calculation below when idle
	
	# Movement logic calculation
	_velocity = Vector2(dirX, dirY).normalized() * (fastMoveSpeed if Input.is_key_pressed(KEY_SHIFT) else moveSpeed)
	_velocity = move_and_slide(_velocity)

	# B. Priority check (Decide which Sprite to show)
	if dirY < 0:
		# Move up
		_show_sprite($SpriteUp)
		$SpriteUp.play("up")
	elif dirY > 0:
		# Move down
		_show_sprite($SpriteDown)
		$SpriteDown.play("down")
	else:
		# Move horizontally only (dirY == 0)
		_show_sprite($SpriteMove)
		$SpriteMove.play("move")

# Helper function: Manage visibility of all Sprites at once
func _show_sprite(active_node: AnimatedSprite):
	# Just list all your Sprite nodes in this array
	var all_sprites = [$SpriteIdle, $SpriteMove, $SpriteUp, $SpriteDown]
	
	for s in all_sprites:
		s.visible = (s == active_node)
