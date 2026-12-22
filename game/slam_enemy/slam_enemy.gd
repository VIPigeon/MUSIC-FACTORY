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

var music_director: MusicDirector

var _first_point: Vector2
var _second_point: Vector2
var _is_moving_back := false


func _ready() -> void:
	set_physics_process(false)


func setup(director: MusicDirector, screen: Rect2) -> void:
	assert(music_director == null, "Ты уже настроил врага, зач ещё раз?")
	assert(scale.x == 1, "Не ставь scale 😒")
	assert(collision.scale.x == 1, "Не ставь scale 😒")

	music_director = director

	var axis := Vector2.RIGHT if direction == Orientation.HORIZONTAL else Vector2.DOWN
	if reverse_order:
		axis = -axis
	_first_point = _find_limit(-axis, screen)
	_second_point = _find_limit(axis, screen)
	music_director.beat.connect(_on_beat)
	set_physics_process(true)


func _find_limit(axis: Vector2, screen: Rect2) -> Vector2:
	var half_size := collision.shape.get_rect().size * 0.5
	var positive := axis == Vector2.RIGHT or axis == Vector2.DOWN
	var edge := screen.end - half_size if positive else screen.position + half_size
	var motion := axis * maxf(0.0, (edge - position).dot(axis))

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.motion = motion
	query.margin = 0.01

	# Эта функция просто имба 🤯
	var fractions := get_world_2d().direct_space_state.cast_motion(query)
	return position + motion * fractions[0]


func _physics_process(_delta: float) -> void:
	# Фаза музыки задаёт положение даже при входе в комнату посреди доли.
	var progress := pow(music_director.progress(), acceleration_power)
	position = _first_point.lerp(_second_point, 1.0 - progress if _is_moving_back else progress)


func _on_beat(_tact: int, _beat: int) -> void:
	position = _first_point if _is_moving_back else _second_point
	wall_hit.emit()
	_is_moving_back = not _is_moving_back


func _on_area_entered(area: Area2D) -> void:
	var player := area.get_parent() as Player
	if player != null:
		player.take_damage(1)


func _on_wall_hit() -> void:
	if is_visible_in_tree() and music_director.claim_sound(sound.stream):
		sound.play()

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
