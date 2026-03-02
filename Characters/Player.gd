extends KinematicBody2D


export var moveSpeed := 200
export var fastMoveSpeed := 300

onready var _animationPlayer := $AnimationPlayer as AnimationPlayer

# 跟踪路径，记录玩家当前行走路径点，原博文作者采用的方式
# 本人已将其移植到了 AIWithPathTracker.gd 中，详细解释参考本人博客文章
# var _trackPoints := []
var _velocity := Vector2.ZERO




func _physics_process(delta: float) -> void:
	var dirX := int(Input.is_action_pressed('move_right')) - int(Input.is_action_pressed('move_left'))
	var dirY := int(Input.is_action_pressed('move_down')) - int(Input.is_action_pressed('move_up'))
	
	# --- 1. 处理左右翻转 (主要影响水平移动和待机) ---
	if dirX != 0:
		var is_left = (dirX < 0)
		$SpriteMove.flip_h = is_left
		$SpriteIdle.flip_h = is_left
		$SpriteUp.flip_h = is_left   # 向上走时如果也想分左右，可以加上
		$SpriteDown.flip_h = is_left # 向下走同理

	# --- 2. 状态切换与逻辑执行 ---
	
	# A. 完全静止
	if dirX == 0 && dirY == 0:
		_show_sprite($SpriteIdle)
		$SpriteIdle.play("idle")
		return # 静止时不执行下面的移动计算
	
	# 移动逻辑计算
	_velocity = Vector2(dirX, dirY).normalized() * (fastMoveSpeed if Input.is_key_pressed(KEY_SHIFT) else moveSpeed)
	_velocity = move_and_slide(_velocity)

	# B. 优先级判断 (决定显示哪个 Sprite)
	if dirY < 0:
		# 向上走
		_show_sprite($SpriteUp)
		$SpriteUp.play("up")
	elif dirY > 0:
		# 向下走
		_show_sprite($SpriteDown)
		$SpriteDown.play("down")
	else:
		# 只有左右走 (dirY == 0)
		_show_sprite($SpriteMove)
		$SpriteMove.play("move")

# 辅助函数：一键管理所有 Sprite 的显隐
func _show_sprite(active_node: AnimatedSprite):
	# 只要在这个数组里列出你所有的 Sprite 节点即可
	var all_sprites = [$SpriteIdle, $SpriteMove, $SpriteUp, $SpriteDown]
	
	for s in all_sprites:
		s.visible = (s == active_node)
