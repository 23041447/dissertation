extends KinematicBody2D

# --- 状态机定义 ---
enum State { PATROL, CHASE }
var current_state = State.PATROL # 默认状态为巡逻遛弯

# --- 基础参数 ---
var speed = 60 # 走路速度
var waypoints = [] 
var current_point_index = 0

# --- 追逐与视觉参数 ---
export(NodePath) var target_path # 在检查器中指定追逐目标（如玩家）
var chase_target: Node2D = null

export var detect_radius := 150.0 # 视野半径：多近能发现目标
export var lose_radius := 250.0   # 丢失半径：目标跑多远会放弃追逐

# --- 雷达触角参数 ---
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
	# 1. 获取打卡点
	var route_node = get_node("../PatrolRoute")
	if route_node:
		for point in route_node.get_children():
			waypoints.append(point.global_position)
			
	# 2. 获取追逐目标
	if target_path:
		chase_target = get_node(target_path)
			
	# 3. 初始化触角
	var dir := Vector2.RIGHT
	for i in range(0, rayCount):
		var ray = Ray.new(raySize, dir.rotated(i * PI * 2.0 / rayCount))
		_rays.append(ray)
	_currentRay = _rays[0]

func _physics_process(delta):
	var target_pos = Vector2.ZERO
	
	# ==========================================
	# 核心逻辑 1：状态机与目标点确认
	# ==========================================
	
	# 【状态：巡逻遛弯】
	if current_state == State.PATROL:
		# 检查是否看到了目标？
		if _can_see_target():
			current_state = State.CHASE # 发现目标！切换到追逐状态
			print("发现目标！开始追逐！")
		else:
			# 继续遛弯逻辑
			if waypoints.size() > 0:
				target_pos = waypoints[current_point_index]
				if global_position.distance_to(target_pos) < 5:
					current_point_index = (current_point_index + 1) % waypoints.size()
					target_pos = waypoints[current_point_index]

	# 【状态：追逐目标】
	if current_state == State.CHASE:
		# 检查目标是否跑太远丢失了，或者被删除了？
		if not is_instance_valid(chase_target) or global_position.distance_to(chase_target.global_position) > lose_radius:
			current_state = State.PATROL # 目标丢失，回去接着遛弯
			print("目标丢失，回去巡逻...")
		else:
			# 紧盯目标
			target_pos = chase_target.global_position

	# ==========================================
	# 核心逻辑 2：雷达避障与移动 (保持原样)
	# ==========================================
	if target_pos != Vector2.ZERO:
		var target_dir = (target_pos - global_position).normalized()
		
		# 更新触角并决策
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
				
	# 刷新雷达线显示
	update()

# --- 视觉检测：判断是否能看到目标 ---
func _can_see_target() -> bool:
	if not is_instance_valid(chase_target): return false
	
	# 1. 距离检测：在视野半径内吗？
	if global_position.distance_to(chase_target.global_position) > detect_radius:
		return false
		
	# 2. 视线检测：中间有墙挡着吗？(隔墙看不见)
	var space_state = get_world_2d().direct_space_state
	var ray_result = space_state.intersect_ray(global_position, chase_target.global_position, [self])
	
	# 如果射线碰到了东西，且碰到的正是我们要追的目标，说明没被墙挡住
	if ray_result and ray_result.collider == chase_target:
		return true
		
	return false

# --- 雷达触角算法 (完全保持不变) ---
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

# --- 绘制雷达线和视野圆圈 ---
func _draw():
	# 1. 画出视野范围（空心圆圈）
	# draw_arc参数: 圆心位置, 半径, 起始角度, 结束角度, 多边形边数(越大约圆), 颜色, 线宽
	
	# 画“发现范围” -> 青色圆圈 (只要目标进入这个圈，就开始追)
	draw_arc(Vector2.ZERO, detect_radius, 0, PI * 2.0, 64, Color(0, 1, 1, 0.6), 2.0)
	
	# 画“丢失范围” -> 橙色圆圈 (目标逃出这个圈，就放弃追击)
	draw_arc(Vector2.ZERO, lose_radius, 0, PI * 2.0, 64, Color(1, 0.5, 0, 0.3), 1.0)

	# 2. 原来的雷达射线代码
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
