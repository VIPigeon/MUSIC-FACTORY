class_name Triangle extends BaseTower

const INACTIVE_COLOR := Color(0.6, 0.6, 0.6)
const ALPHA_CUTOFF_MATERIAL := preload("res://game/tower/triangle/alpha_cutoff.tres")

## На сколько ударов делится полный оборот
@export var steps_per_turn := 12
## для плавного поворота
@export var turn_time := 0.2

@onready var sprite := $AnimatedSprite2D
## вершины берем прямо из полигона коллизии
@onready var shape: CollisionPolygon2D = $SplitArea/CollisionPolygon2D

var target_rotation := 0.0
var tween: Tween
var hit_pending := false


func _ready() -> void:
	sprite.play("idle")
	$SplitArea.area_entered.connect(_on_split_area_entered)


func shoot() -> void:
	hit_pending = false
	if tween:
		tween.kill()
	tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "rotation", target_rotation, turn_time)


## Расстояние до первого касания по траектории пули
func distance_from(origin: Vector2, direction: Vector2, radius: float) -> float:
	var start := (origin - position).rotated(-target_rotation)
	var contour := Geometry2D.offset_polygon(shape.polygon, radius, Geometry2D.JOIN_ROUND)[0]
	if Geometry2D.is_point_in_polygon(start, contour):
		return 0.0
	var end := start + direction.rotated(-target_rotation) * start.length()
	# Для пуль, летящих мимо, сохраняем расчёт скорости по линии к центру.
	for destination in [end, Vector2.ZERO]:
		var nearest := INF
		for i in contour.size():
			var point = Geometry2D.segment_intersects_segment(
				start, destination, contour[i - 1], contour[i]
			)
			if point != null:
				nearest = minf(nearest, start.distance_to(point))
		if nearest < INF:
			return nearest
	return 0.0


## попавший снаряд пропадает, а из центра к каждой вершине вылетает новый
func _on_split_area_entered(area: Area2D) -> void:
	var bullet := area as Bullet
	if bullet == null or bullet.is_queued_for_deletion():
		return
	# свои снаряды вылетают из центра и летят от него
	if bullet.direction.dot(bullet.global_position - global_position) >= 0.0:
		return

	bullet.queue_free()
	# Следующий выстрел на том же бите уже должен учитывать новый угол
	if not hit_pending:
		target_rotation += TAU / steps_per_turn
		hit_pending = true
	for vertex in shape.polygon:
		var direction := (shape.to_global(vertex) - global_position).normalized()
		_shoot.call_deferred(direction)


## готовит треугольник на продаже: затемненный спрайт
static func setup_on_sale(tower_on_sale: TowerOnSale) -> void:
	tower_on_sale.sprite.play("idle")
	tower_on_sale.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tower_on_sale.sprite.material = ALPHA_CUTOFF_MATERIAL
	tower_on_sale.sprite.scale = Vector2(0.03125, 0.031185031)
	tower_on_sale.sprite.modulate = INACTIVE_COLOR
