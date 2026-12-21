class_name Bullet extends Area2D

var direction: Vector2 = Vector2.RIGHT


func _physics_process(delta: float) -> void:
	var distance: float = Config.bullet_speed * delta # для дебага так проще
	position += direction * distance
