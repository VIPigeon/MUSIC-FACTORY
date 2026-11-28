class_name SlamEnemy extends Area2D

signal wall_hit

## Чем больше значение, тем медленнее старт и быстрее удар об стену.
@export_range(1.1, 6.0, 0.1) var acceleration_power: float = 3.0
@export var start_moving_right: bool = true

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var sound: AudioStreamPlayer2D = $AudioStreamPlayer2D

var music_director: MusicDirector
var _left_x: float
var _right_x: float
var _from_x: float
var _target_x: float
var _starting_progress: float
var _is_moving_right: bool = true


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
	var half_width := collision.shape.get_rect().size.x * 0.5

	# 4 белых мягких стены.
	_left_x = screen.position.x + half_width
	_right_x = maxf(_left_x, screen.end.x - half_width)
	_detect_wall_boundaries(half_width)
	# ^ Поскольку этот противник двигается очень быстро, мне пришлось делать
	# чертов raycast для определения границ, иначе он проходит через стены.
	_from_x = position.x
	_is_moving_right = start_moving_right
	_target_x = _right_x if _is_moving_right else _left_x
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
	position.x = lerpf(_from_x, _target_x, pow(progress, acceleration_power))


func _on_area_entered(area: Area2D) -> void:
	var player := area as Player
	if player != null:
		player.take_damage(1)
		return


func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer and body.is_in_group("Wall"):
		Log.debug("Slam столкнулся со стеной")
		wall_hit.emit()
		_reverse_direction()


func _detect_wall_boundaries(half_width: float) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

	Log.debug("Номер кадра физики для ray-cast: %s" % get_tree().get_frame())

	var space_state := get_world_2d().direct_space_state
	var ray_length := 2000.0

	var left_query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + Vector2.LEFT * ray_length,
	)

	var left_hit := space_state.intersect_ray(left_query)
	if not left_hit.is_empty():
		_left_x = left_hit.position.x + half_width

	var right_query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + Vector2.RIGHT * ray_length,
	)
	var right_hit := space_state.intersect_ray(right_query)
	if not right_hit.is_empty():
		_right_x = right_hit.position.x - half_width


func _reverse_direction() -> void:
	_is_moving_right = not _is_moving_right
	_from_x = position.x
	_target_x = _right_x if _is_moving_right else _left_x
	_starting_progress = music_director.current_time / music_director.seconds_per_beat()
	Log.debug("Slam поменял направление, теперь _traget_x = %s" % _target_x)


func _on_beat(_tact: int, _beat: int) -> void:
	position.x = _target_x
	wall_hit.emit()
	#sound.play()
	_from_x = _target_x
	_target_x = _left_x if _target_x == _right_x else _right_x
	_starting_progress = 0.0
