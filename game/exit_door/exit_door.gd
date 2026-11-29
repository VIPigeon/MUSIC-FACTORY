class_name ExitDoor extends Node2D

signal exited

@export var cost := 0

@onready var shop: TowerOnSale = $Shop
@onready var sprite: Sprite2D = $Sprite2D
var is_open := false
var _has_exited := false


func _ready() -> void:
	shop.cost_label.position.y = 8.0 - shop.position.y
	shop.cost = cost
	shop.paid.connect(_open)
	$ExitArea.area_entered.connect(_on_exit_area_entered)


func update_progress(active: int, total: int) -> void:
	if shop.purchase_enabled:
		return
	if active < total:
		shop.cost_label.text = "%d/%d" % [active, total]
		return
	sprite.frame = 1
	shop.enable_purchase()


func _open() -> void:
	is_open = true
	sprite.frame = 2
	$ExitArea/CollisionShape2D.set_deferred("disabled", false)


func _on_exit_area_entered(area: Area2D) -> void:
	if not _has_exited and area.get_parent() is Player:
		_has_exited = true
		exited.emit()
