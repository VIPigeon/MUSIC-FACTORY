class_name SlamEnemy extends Area2D

signal wall_hit

## Чем больше значение, тем медленнее старт и быстрее удар об стену.
@export_range(1.1, 6.0, 0.1) var acceleration_power: float = 3.0

## Двигаться по горизонтали или по вертикали?
@export var direction: Orientation = Orientation.HORIZONTAL

## По-умолчанию (значение [code]false[/code]) следующее поведение:[br][br]
## - если [code]direction = HORIZONTAL[/code], то сначала идёт к правой
## границе, потом к левой.[br][br]
## - если [code]direction = VERTICAL[/code], то сначала идёт к нижней
## границе, потом к верхней.[br][br]
## Если значение [code]true[/code], то начальное направление будет противоположным.
@export var reverse_order: bool = false

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var sound: AudioStreamPlayer2D = $AudioStreamPlayer2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

## Половина ширины Slam.
@onready var _half_width := collision.shape.get_rect().size.x * 0.5
## Половина высоты Slam.
@onready var _half_height := collision.shape.get_rect().size.x * 0.5

var music_director: MusicDirector

## Первая граница движения. Её смысл зависит от [member direction] и
## [member reverse_order].
var _first_point: Vector2 = Vector2(-1_999_999.0, -1_999_999.0)
# очевидно плохая точка, для дебага ^

## Вторая граница движения. Её смысл зависит от [member direction] и
## [member reverse_order].
var _second_point: Vector2 = Vector2(1_999_999.0, 1_999_999.0)
# очевидно плохая точка, для дебага ^

## Откуда сейчас двигается.
var _from_point: Vector2 = Vector2(1_999_999.0, 1_999_999.0)
# очевидно плохая точка, для дебага ^

## Куда сейчас двигается.
var _target_point: Vector2 = Vector2(1_999_999.0, 1_999_999.0)
# очевидно плохая точка, для дебага ^

## Двигается ли уже в обратную сторону?
var _is_moving_back: bool = false

## Завершился ли первый [member update_wall_boundaries]?
var _is_raycast_completed: bool = false

var _starting_progress: float


func setup(
	director: MusicDirector,
	screen: Rect2 = Rect2(
		Vector2.ZERO,
		Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"),
		),
	),
) -> void:
	assert(music_director == null, "Ты уже настроил врага, зач ещё раз?")
	music_director = director

	assert(scale.x == 1, "Не ставь scale 😒")
	assert(collision.scale.x == 1, "Не ставь scale 😒")

	_init_default_borders(screen)

	# | Поскольку этот противник двигается очень быстро, мне пришлось делать
	# ↓ чертов raycast для определения границ, иначе он проходит через стены.
	await update_wall_boundaries()

	if (
		not is_equal_approx(_first_point.x, _second_point.x)
		and not is_equal_approx(_first_point.y, _second_point.y)
	):
		Log.warn(
			"У slam пограничные точки отличаются по обеим осям: точка 1 = %s; точка 2 = %s"
			% [_first_point, _second_point]
		)

	# Правильное начальное направление уже заложено в этих точках
	_from_point = _first_point
	_target_point = _second_point

	_starting_progress = music_director.current_time / music_director.seconds_per_beat()

	music_director.beat.connect(_on_beat)


# не используйте обычный _process для физики/движения/коллизий
func _physics_process(_delta: float) -> void:
	var progress := music_director.progress()
	progress = clampf(
		(progress - _starting_progress) / maxf(1.0 - _starting_progress, 0.000001),
		0.0,
		1.0,
	)

	# Чуть-чуть дождаться, пока raycast завершится и даст нормальные границы
	if not _is_raycast_completed:
		return

	if direction == Orientation.HORIZONTAL:
		var new_x: float = lerpf(_from_point.x, _target_point.x, pow(progress, acceleration_power))
		position.x = new_x
	elif direction == Orientation.VERTICAL:
		var new_y: float = lerpf(_from_point.y, _target_point.y, pow(progress, acceleration_power))
		position.y = new_y


func _on_area_entered(area: Area2D) -> void:
	var player := area.get_parent() as Player
	if player != null:
		player.take_damage(1)
		return


func _on_body_entered(body: Node2D) -> void:
	# Коллизия со стенами.
	if body is TileMapLayer and body.is_in_group("Wall"):
		Log.debug("Slam столкнулся со стеной")
		wall_hit.emit()
		_reverse_direction()


func update_wall_boundaries() -> void:
	# Если этот метод вызвать при старте сцены в _ready, то коллизии уровня
	# ещё не успеют зарегистрироваться. Практическим путём выяснил, что
	# этот метод должен стартовать на 2-ом кадре, иначе не сработает.
	while get_tree().get_frame() < 2:
		await get_tree().physics_frame

	Log.debug("Номер кадра физики для ray-cast: %s" % get_tree().get_frame())

	var space_state := get_world_2d().direct_space_state
	var ray_length := 2000.0

	var first_query_end: Vector2
	var second_query_end: Vector2
	if direction == Orientation.HORIZONTAL:
		# В GDScript нельзя нормально свапнуть вектора, поэтому такая дичь.
		if reverse_order:
			first_query_end = global_position + Vector2.RIGHT * ray_length
			second_query_end = global_position + Vector2.LEFT * ray_length
		else:
			first_query_end = global_position + Vector2.LEFT * ray_length
			second_query_end = global_position + Vector2.RIGHT * ray_length
	elif direction == Orientation.VERTICAL:
		if reverse_order:
			first_query_end = global_position + Vector2.DOWN * ray_length
			second_query_end = global_position + Vector2.UP * ray_length
		else:
			first_query_end = global_position + Vector2.UP * ray_length
			second_query_end = global_position + Vector2.DOWN * ray_length

	var first_query := PhysicsRayQueryParameters2D.create(global_position, first_query_end)
	var second_query := PhysicsRayQueryParameters2D.create(global_position, second_query_end)

	var first_hit: Dictionary = space_state.intersect_ray(first_query)
	if not first_hit.is_empty():
		_first_point = first_hit.position
		if direction == Orientation.HORIZONTAL:
			var delta_x: float = -_half_width if reverse_order else _half_width
			_first_point.x += delta_x
		elif direction == Orientation.VERTICAL:
			var delta_y: float = -_half_height if reverse_order else _half_height
			_first_point.y += delta_y

	var second_hit: Dictionary = space_state.intersect_ray(second_query)
	if not second_hit.is_empty():
		_second_point = second_hit.position
		if direction == Orientation.HORIZONTAL:
			var delta_x: float = _half_width if reverse_order else -_half_width
			_second_point.x += delta_x
		elif direction == Orientation.VERTICAL:
			var delta_y: float = _half_height if reverse_order else -_half_height
			_second_point.y += delta_y

	_is_raycast_completed = true


func _reverse_direction() -> void:
	_is_moving_back = not _is_moving_back
	_from_point = _second_point if _is_moving_back else _first_point
	_target_point = _first_point if _is_moving_back else _second_point
	_starting_progress = music_director.current_time / music_director.seconds_per_beat()
	Log.debug("Slam поменял направление, теперь _target_point = %s" % _target_point)


func _on_beat(_tact: int, _beat: int) -> void:
	position = _target_point
	wall_hit.emit()
	#sound.play()
	_from_point = _target_point
	_target_point = _first_point if _is_moving_back else _second_point
	_starting_progress = 0.0


func _init_default_borders(screen: Rect2) -> void:
	if direction == Orientation.HORIZONTAL:
		# В GDScript нельзя нормально свапнуть вектора, поэтому такая дичь.
		if reverse_order:
			_first_point = Vector2(screen.end.x - _half_width, position.y)
			_second_point = Vector2(screen.position.x + _half_width, position.y)
		else:
			_first_point = Vector2(screen.position.x + _half_width, position.y)
			_second_point = Vector2(screen.end.x - _half_width, position.y)
	elif direction == Orientation.VERTICAL:
		if reverse_order:
			_first_point = Vector2(screen.end.y - _half_width, position.y)
			_second_point = Vector2(screen.position.y + _half_width, position.y)
		else:
			_first_point = Vector2(screen.position.y + _half_width, position.y)
			_second_point = Vector2(screen.end.y - _half_width, position.y)


func _on_wall_hit() -> void:
	var moving_positive := reverse_order == _is_moving_back
	var impact_animation: StringName
	if direction == Orientation.HORIZONTAL:
		impact_animation = &"hit_right" if moving_positive else &"hit_left"
		sprite.offset = Vector2(3.0 if moving_positive else -3.0, 0.0)
	else:
		impact_animation = &"hit_down" if moving_positive else &"hit_up"
		sprite.offset = Vector2(0.0, 2.0 if moving_positive else -2.0)

	sprite.play(impact_animation, 1.0 / music_director.seconds_per_beat())
	sprite.set_frame_and_progress(0, 0.0)


func _on_impact_finished() -> void:
	sprite.animation = &"flight"
	sprite.offset = Vector2.ZERO
