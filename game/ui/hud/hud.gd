class_name HUD extends Control

@export var heart_bar: HUDHeartBar
@export var currency: HUDCurrency


func _draw() -> void:
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2.0, 2.0)), Color("272946"), false, 2.0)
