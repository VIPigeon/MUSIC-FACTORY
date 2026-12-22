class_name TowerController

const EARN_MONEY_SCENE := preload("res://game/effect/earn_money/earn_money.tscn")

var towers: Array[BaseTower]

var _level: LevelRoot
var _bank: Bank
var _bullet_controller: BulletController
var _music: MusicDirector
var _earned_by_position: Dictionary[Vector2, int]


func _init(level: LevelRoot, bank: Bank, music: MusicDirector) -> void:
	_level = level
	_bank = bank
	_music = music
	_bullet_controller = BulletController.new(level)


func register_tower(shop: TowerOnSale, track: TowerTrack) -> void:
	var tower := shop.get_tower() as BaseTower
	tower.track = track
	if tower is PlayerShooter:
		tower.target = _level.player
	if shop.rhythm_target != null:
		tower.shot.connect(_on_linked_shot.bind(shop.rhythm_target.get_tower()))
	else:
		tower.shot.connect(_bullet_controller.spawn_bullet)
	tower.shot.connect(_award_money)
	shop.bought.connect(_on_tower_bought)
	register_purchase(shop)


## подключает оплату башни или двери к общему банку
func register_purchase(shop: TowerOnSale) -> void:
	shop.spend_coins_request.connect(_on_spend_requested.bind(shop))


func _on_spend_requested(coins: int, shop: TowerOnSale) -> void:
	if _bank.spend(coins):
		shop.spend_coins(coins)
	else:
		shop.reject_spend_coins()


func _on_tower_bought(tower: Node2D) -> void:
	towers.append(tower as BaseTower)


func _on_linked_shot(position: Vector2, direction: Vector2, triangle: Triangle) -> void:
	var bullet := _bullet_controller.spawn_bullet(position, direction)
	if triangle not in towers or Config.bullet_speed <= 0.0:
		return

	var distance := triangle.distance_from(position, direction, bullet.radius)
	if distance <= 0.0:
		return
	var normal_time := distance / Config.bullet_speed
	var seconds := _music.seconds_per_beat()
	# Оставляем физике время обнаружить касание и отправить сигнал Area2D до бита
	var lead := 2.0 * bullet.get_physics_process_delta_time()
	lead += 0.5 * bullet.get_process_delta_time()

	# Выбираем ноту, для которой скорость ближе всего к обычной
	var best_error := INF
	var last_step := floori((bullet.lifetime + _music.current_time) / seconds)
	for step in range(1, last_step + 1):
		var beat := (_music.current_beat + step) % _music.beats_in_tact
		var flight_time := step * seconds - _music.current_time - lead
		if flight_time <= 0.0 or triangle.track.sound_at(beat) == null:
			continue
		var speed_scale := normal_time / flight_time
		var error := absf(speed_scale - 1.0)
		if error < best_error:
			best_error = error
			bullet.speed_scale = speed_scale
		if flight_time >= normal_time:
			break


func _award_money(position: Vector2, _direction: Vector2) -> void:
	_bank.earn(1)
	# пройденная фабрика продолжает приносить доход
	if not _level.visible:
		return
	if not _earned_by_position.has(position):
		_show_earned_money.call_deferred(position)
	_earned_by_position[position] = _earned_by_position.get(position, 0) + 1


func _show_earned_money(position: Vector2) -> void:
	var effect := EARN_MONEY_SCENE.instantiate() as Label
	effect.text = "+%d" % _earned_by_position[position]
	effect.position = position + Vector2(-6, -12)
	_level.add_child(effect)
	_earned_by_position.erase(position)
