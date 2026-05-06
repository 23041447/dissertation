extends PathFollow2D

var speed = 60 # 环绕的速度，随便改

func _process(delta):
	# offset 就是滑车在轨道上的距离，不断增加距离，它就会一直往前跑
	offset += speed * delta
