class_name Bullet extends Area2D

## Время жизни пули в секундах.
@export_range(0.01, 120.0, 0.01, "or_greater", "suffix:s") var lifetime := 40.0

var direction: Vector2 = Vector2.RIGHT
var speed_scale := 1.0

@onready var radius: float = $CollisionShape2D.shape.radius


func _ready() -> void:
	$KillParentAfterTimeout.start(lifetime)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(&"Wall"):
		queue_free()


func _physics_process(delta: float) -> void:
	position += direction * Config.bullet_speed * speed_scale * delta
