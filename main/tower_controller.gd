class_name TowerController

const EARN_MONEY_SCENE := preload("res://game/effect/earn_money/earn_money.tscn")

var towers: Array[BaseTower]

var _level: LevelRoot
var _bank: Bank
var _bullet_controller: BulletController
var _earned_by_position: Dictionary[Vector2, int]


func _init(level: LevelRoot, bank: Bank) -> void:
	_level = level
	_bank = bank
	_bullet_controller = BulletController.new(level)


func register_tower(shop: TowerOnSale, track: TowerTrack) -> void:
	var tower := shop.get_tower() as BaseTower
	tower.track = track
	if tower is PlayerShooter:
		tower.target = _level.player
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
