class_name Bullet extends Area2D

var direction: Vector2 = Vector2.RIGHT
var speed_scale := 1.0

@onready var radius: float = $CollisionShape2D.shape.radius
@onready var lifetime: float = $KillParentAfterTimeout.wait_time


func _physics_process(delta: float) -> void:
	var distance: float = Config.bullet_speed * delta # для дебага так проще
	position += direction * Config.bullet_speed * speed_scale * delta
