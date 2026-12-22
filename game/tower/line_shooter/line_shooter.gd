class_name LineShooter extends BaseTower

enum Direction {
	RIGHT,
	LEFT,
	DOWN,
	UP,
}

const VECTOR_BY_DIRECTION := {
	Direction.RIGHT: Vector2.RIGHT,
	Direction.LEFT: Vector2.LEFT,
	Direction.DOWN: Vector2.DOWN,
	Direction.UP: Vector2.UP,
}

const ANIMATION_SUFFIX_BY_DIRECTION := {
	Direction.RIGHT: "_right",
	# отдельной анимации влево нет, отражаем правую
	Direction.LEFT: "_right",
	Direction.DOWN: "_down",
	Direction.UP: "_up",
}

const INACTIVE_COLOR := Color(0.6, 0.6, 0.6)
const SALE_DIRECTION_META := &"line_shooter_direction"
const SHOT_OFFSET_DISTANCE := 9.0

@export var direction := Direction.RIGHT:
	set(value):
		direction = value
		if is_node_ready():
			play_animation(sprite, direction, "idle")

@onready var sprite := $AnimatedSprite2D


func _ready() -> void:
	play_animation(sprite, direction, "idle")
	sprite.animation_finished.connect(
		func():
			play_animation(sprite, direction, "idle"),
	)


func shoot() -> void:
	play_animation(sprite, direction, "shoot")
	var shot_direction: Vector2 = VECTOR_BY_DIRECTION[direction]
	super._shoot(shot_direction, shot_direction * SHOT_OFFSET_DISTANCE)


# NOTE насколько я понимаю, с новым TowerOnSale в этой функции нет смысла. Дима.
## готовит клавишу на продаже: случайное направление и затемненный спрайт.
static func setup_on_sale(tower_on_sale: TowerOnSale) -> void:
	# TODO пока направление случайное
	# когда генерация будет задавать его сама, передавать направление параметром сюда
	var direction_: Direction = Direction.values().pick_random()
	# запоминаем направление прямо на продающейся башне, его заберет купленная
	tower_on_sale.set_meta(SALE_DIRECTION_META, direction_)
	play_animation(tower_on_sale.sprite, direction_, "idle")
	tower_on_sale.sprite.modulate = INACTIVE_COLOR


func take_direction_from(tower_on_sale: TowerOnSale) -> void:
	direction = tower_on_sale.get_meta(SALE_DIRECTION_META)


static func play_animation(sprite_: AnimatedSprite2D, direction_: Direction, action: String) -> void:
	sprite_.flip_h = direction_ == Direction.LEFT
	sprite_.play(action + ANIMATION_SUFFIX_BY_DIRECTION[direction_])
	# play() той же анимации не перезапускает ее, а выстрел должен начинаться сначала
	sprite_.frame = 0
