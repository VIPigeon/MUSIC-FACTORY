extends Node
## Post-processor для .tmx уровней.
##
## Добавляет на уровень из Tiled сцены из Godot: игрок, спавнеры башен и т.п.

const SPAWN_CONFIG_PATH := "res://game/level_root/tmx_post_processor/tmx_post_config.tres"


## Скрипт (класс) для корня уровня.
const ROOT_LEVEL_SCRIPT: Script = preload("res://game/level_root/level_root.gd")

const SLAM_ENEMY_SCENE := preload("res://game/slam_enemy/slam_enemy.tscn")
const EXIT_DOOR_SCENE = preload("res://game/exit_door/exit_door.tscn")
const TOWER_ON_SALE_SCENE = preload("res://game/tower/tower_on_sale/tower_on_sale.tscn")
const TOWERS_ON_SALE_CONTAINER_NAME = "TowerOnSaleContainer"
const TOWERS_CONTAINER_NAME = "TowersContainer"

var _spawn_config: TmxPostConfig

## Тайловые слои по именам.
var _tile_layers: Dictionary[String, TileMapLayer] = { }

## Упорядоченный список всех тайловых слоёв в изначальном порядке.
var _ordered_layers: Array[TileMapLayer] = []

## Слой со спавном сущностей.
var _spawn_layer: TileMapLayer = null

## Слой со стенами локации.
var _wall_layer: TileMapLayer = null


## Пост-обработка импортируемой сцены из tmx файла. [br]
## [br]
## [param base_node] - [Node2D] с корнем импортируемой .tmx сцены.
func _post_process(base_node: Node2D) -> Node2D:
	# Я переключал ветки и постоянно слетал импорт, поэтому заменил preload на это.
	_spawn_config = ResourceLoader.load(SPAWN_CONFIG_PATH, "Resource", ResourceLoader.CACHE_MODE_IGNORE) as TmxPostConfig
	_cache_tile_layers(base_node)

	if _spawn_config == null:
		Log.err("Отсутствует конфигурация для спавна объектов, пропускаю пост-обработку сцены")
		return

	if not _spawn_layer:
		Log.err(
			"Слой для спавна '%s' не обнаружен, пропускаю пост-обработку сцены"
			% _spawn_config.spawn_layer_name
		)
		return

	var root_node: LevelRoot = _init_root_node(base_node)
	var towers_container: Node2D = _init_towers_container(root_node)
	var towers_on_sale_container: Node2D = _init_towers_on_sale_container(root_node)

	root_node.towers_container = towers_container
	root_node.towers_on_sale_container = towers_on_sale_container

	_import_exit_door(root_node)

	var used_cells: Array[Vector2i] = _spawn_layer.get_used_cells()
	for cell in used_cells:
		_process_spawn_cell(_spawn_layer, cell, root_node)
	_import_tower_objects(root_node)

	# вместо удаления тайлов, просто отключаю слой
	# эти тайлы потом будут полезны для определения бывших тайлов со спавном
	_spawn_layer.enabled = false
	Log.info("Слой со спавном отключён после обработки")

	return base_node


## Закэшировать текущие тайловые слои, чтобы в дальнейшем не обходить всех детей. [br]
## [br]
## [param base_node] - [Node2D] с корнем импортируемой .tmx сцены.
func _cache_tile_layers(base_node: Node2D) -> void:
	_tile_layers.clear()
	_ordered_layers.clear()
	for child in base_node.get_children():
		if child is TileMapLayer:
			_tile_layers[child.name] = child
			_ordered_layers.append(child)

	if _spawn_config != null:
		_spawn_layer = _tile_layers.get(_spawn_config.spawn_layer_name)
		_wall_layer = _tile_layers.get(_spawn_config.wall_layer_name)
		_wall_layer.add_to_group("Wall", true)


func _import_exit_door(root_node: LevelRoot) -> void:
	var cost: Variant = root_node.get_meta("exit_door_cost", -1)
	for layer: TileMapLayer in root_node.find_children("*", "TileMapLayer", true, false):
		for cell: Vector2i in layer.get_used_cells():
			var tile: TileData = layer.get_cell_tile_data(cell)
			if tile == null or tile.get_meta("exit_door", false) != true:
				continue
			if not cost is int or cost < 0:
				push_error("Укажите целое неотрицательное свойство карты exit_door_cost в Tiled.")
				return
			var door: ExitDoor = EXIT_DOOR_SCENE.instantiate()
			door.position = root_node.to_local(layer.to_global(layer.map_to_local(cell)))
			door.cost = cost
			root_node.add_child(door, true)
			door.owner = root_node
			root_node.exit_door = door
			layer.erase_cell(cell)
			return


## Обработать тайл под спавн.
func _process_spawn_cell(layer: TileMapLayer, cell: Vector2i, root_node: LevelRoot) -> void:
	Log.debug("Обработка ячейки %s из слоя %s" % [cell, layer.name])

	# Игрок
	if layer.get_cell_tile_data(cell).has_meta(_spawn_config.player_tag):
		var player: Player = _spawn_config.player_scene.instantiate()
		player.position = layer.map_to_local(cell)
		root_node.add_child(player, true)
		player.owner = root_node
		root_node.player = player
		Log.info("Игрок %s добавлен в позицию %s" % [player.name, player.position])
		return

	var tile := layer.get_cell_tile_data(cell)
	if tile.get_meta("slam_enemy", false):
		var axis := _get_tower_direction(tile, cell)
		var slam := SLAM_ENEMY_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as SlamEnemy
		slam.position = root_node.to_local(layer.to_global(layer.map_to_local(cell)))
		slam.direction = VERTICAL if axis.y != 0 else HORIZONTAL
		slam.reverse_order = axis == Vector2.LEFT or axis == Vector2.UP
		root_node.add_child(slam, true)
		slam.owner = root_node
		return

	# Всё остальное
	var cnt: int = 0
	var spawn_map: Dictionary[String, PackedScene] = _spawn_config.spawn_map
	for key: String in spawn_map.keys():
		if not layer.get_cell_tile_data(cell).get_meta(key, false):
			continue
		cnt += 1

		var tower_scene: PackedScene = spawn_map[key]
		if tower_scene == null:
			Log.warn(
				"Ошибка определения сцены для башни с тегом (ключем) %s в позиции %s" % [key, cell]
			)

		var tower_on_sale_position: Vector2 = layer.map_to_local(cell)
		var direction := _get_tower_direction(layer.get_cell_tile_data(cell), cell)
		_create_tower_on_sale(root_node, tower_scene, tower_on_sale_position, direction)

	if cnt == 0:
		Log.warn("Ячейка спавна в позиции %s ничего не заспавнила" % [cell])

	if cnt > 1:
		Log.warn(
			"Ячейка спавна в позиции %s совпадает с несколькими ключами,
			возможно в одной точке находится несколько противников"
			% [cell]
		)

	Log.debug("Конец обработки ячейки %s из слоя %s" % [cell, layer.name])


## YATI сохраняет ссылки на тайловые объекты в shooters как список их ID
func _import_tower_objects(level: LevelRoot) -> void:
	var layer := level.get_node_or_null("towers")
	if layer == null:
		return

	var shops: Dictionary[String, TowerOnSale] = {}
	var shooters: Dictionary[TowerOnSale, Array] = {}
	for sprite in layer.get_children():
		if not sprite is Sprite2D:
			continue
		var center := level.to_local(sprite.to_global(sprite.get_rect().get_center()))
		var cell := _spawn_layer.local_to_map(center)
		var matched := false
		for key in _spawn_config.spawn_map:
			if not sprite.get_meta(key, false):
				continue
			matched = true
			var shop := _create_tower_on_sale(
				level, _spawn_config.spawn_map[key], center, _get_tower_direction(sprite, cell)
			)
			shop.cost = maxi(0, int(sprite.get_meta("cost", 10)))
			if sprite.has_meta("id"):
				shops[str(sprite.get_meta("id"))] = shop
			if key == "triangle" and sprite.has_meta("shooters"):
				var links: Variant = sprite.get_meta("shooters")
				if links is Array:
					shooters[shop] = links
				else:
					Log.warn("Свойство shooters у %s должно быть списком объектов" % sprite.name)
			break
		if not matched:
			push_warning("Объект %s из слоя towers не найден в spawn_map" % sprite.name)

	# Стрелок может идти в файле после треугольника
	for triangle in shooters:
		for id in shooters[triangle]:
			var source: TowerOnSale = shops.get(str(id))
			if source == null or source == triangle:
				Log.warn("Проверьте ссылку shooters на объект %s и Add ID As Metadata" % id)
			elif source.rhythm_target != null:
				Log.warn("Стрелок %s уже связан с треугольником" % id)
			else:
				source.rhythm_target = triangle
	layer.free()


func _get_tower_direction(tile_data: Object, cell: Vector2i) -> Vector2:
	if not tile_data.has_meta(_spawn_config.direction_key):
		Log.warn(
			"У тайла в позиции %s не найден ключ направления '%s'"
			% [cell, _spawn_config.direction_key]
		)
		return Vector2.DOWN # дефолтное значение

	var map_direction: Dictionary[String, Vector2] = {
		"up": Vector2.UP,
		"right": Vector2.RIGHT,
		"down": Vector2.DOWN,
		"left": Vector2.LEFT,
	}
	var direction_str: String = tile_data.get_meta(_spawn_config.direction_key)
	direction_str = direction_str.to_lower()

	if not map_direction.has(direction_str):
		Log.warn("У тайла в позиции %s неизвестное направление '%s'" % [cell, direction_str])
		return Vector2.DOWN # дефолтное значение

	return map_direction[direction_str]


func _init_root_node(base_node: Node) -> LevelRoot:
	base_node.set_script(ROOT_LEVEL_SCRIPT)
	Log.info("К корню уровня прикреплён скрипт %s" % ROOT_LEVEL_SCRIPT)
	var root_node := base_node as LevelRoot
	root_node.spawn_layer = _spawn_layer
	root_node.wall_layer = _wall_layer
	root_node.tile_layers = _tile_layers
	return root_node


func _init_towers_container(root_node: LevelRoot) -> Node2D:
	var towers_container = Node2D.new()
	towers_container.name = TOWERS_CONTAINER_NAME
	root_node.add_child(towers_container, true)
	towers_container.owner = root_node
	Log.info("Создан контейнер для башен %s" % towers_container.name)
	return towers_container


func _init_towers_on_sale_container(root_node: LevelRoot) -> Node2D:
	var towers_on_sale_container = Node2D.new()
	towers_on_sale_container.name = TOWERS_ON_SALE_CONTAINER_NAME
	root_node.add_child(towers_on_sale_container, true)
	towers_on_sale_container.owner = root_node
	Log.info("Создан контейнер для магазинов башен %s" % towers_on_sale_container.name)
	return towers_on_sale_container


func _create_tower_on_sale(
	root_node: LevelRoot,
	tower_scene: PackedScene,
	tower_on_sale_position: Vector2,
	direction: Vector2,
) -> TowerOnSale:
	var tower_on_sale: TowerOnSale = TOWER_ON_SALE_SCENE.instantiate()
	root_node.towers_on_sale_container.add_child(tower_on_sale, true)
	tower_on_sale.position = tower_on_sale_position
	tower_on_sale.owner = root_node
	tower_on_sale.direction = direction
	tower_on_sale.tower_container = root_node.towers_container
	tower_on_sale.tower_scene = tower_scene
	Log.info(
		"Магазин башни %s добавлен в позицию %s" % [tower_on_sale.name, tower_on_sale.position]
	)
	return tower_on_sale
