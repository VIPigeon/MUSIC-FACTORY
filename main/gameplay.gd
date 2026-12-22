class_name Gameplay

signal victory
signal loss

const LEVEL_PATH := "res://game/levels/factory_%d.tmx"
const TRIANGLE_TRACK := preload("res://game/tower/triangle/track.tres")
const TRACKS: Array[TowerTrack] = [
	preload("res://resource/tracks/calimba1.tres"),
	preload("res://resource/tracks/calimba2.tres"),
	preload("res://resource/tracks/calimba3.tres"),
	preload("res://resource/tracks/calimba4.tres"),
	preload("res://resource/tracks/hat.tres"),
	preload("res://resource/tracks/kick.tres"),
	preload("res://resource/tracks/metal.tres"),
	preload("res://resource/tracks/wood.tres"),
]
const HUD_SCENE := preload("res://game/ui/hud/hud.tscn")

var world_node: Node2D
var gui_node: Control
var player_bank: Bank
var music_director: MusicDirector
var health: Health
var game_rect: Rect2

var _level_number := 0
var _current_level: LevelRoot
var _tower_controllers: Array[TowerController]
var _sound_players: Dictionary[AudioStream, AudioStreamPlayer]
var _hud: HUD


func _init(world: Node2D, gui: Control) -> void:
	world_node = world
	gui_node = gui
	player_bank = Bank.new(Config.starting_money)
	game_rect = Rect2(
		Vector2.ZERO,
		Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"),
		),
	)
	health = Health.new(Config.player_health)
	health.dead.connect(loss.emit)
	music_director = MusicDirector.new()
	music_director.beat.connect(_on_beat)


func tick(delta: float) -> void:
	music_director.tick(delta)

	#if player != null:
		#var margin := player.wall_shape.size / 2 + Vector2(2, 2) # Толщина рамки HUD — 2 пикселя.
		#player.position = player.position.clamp(margin, hud	.size - margin)


func create_game() -> void:
	if _level_number > 0:
		return
	_load_level(1)
	if _current_level == null:
		return
	_hud = HUD_SCENE.instantiate()
	_hud.heart_bar.health = health
	gui_node.add_child(_hud)
	_hud.currency.show_currency(player_bank.money.value)
	player_bank.money.changed.connect(_hud.currency.show_currency)


func _load_level(number: int) -> void:
	var path: String = LEVEL_PATH % number
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Не удалось загрузить карту %s." % path)
		return
	var instance := scene.instantiate()
	var level := instance as LevelRoot
	if level == null or level.player == null or level.exit_door == null:
		push_error("В карте %s отсутствует LevelRoot, игрок или дверь выхода." % path)
		if instance != null:
			instance.free()
		return

	if _current_level != null:
		_current_level.player.process_mode = Node.PROCESS_MODE_DISABLED
		_current_level.hide()
		# разводим физические объекты фабрик по разным участкам мира
		# альтернатива — переносить пройденные фабрики в SubViewport с отдельным World2D
		_current_level.position.x = -10000.0 * _level_number

	level.player.health = health
	level.exit_door.exited.connect(_on_exit, CONNECT_DEFERRED)
	var controller := TowerController.new(level, player_bank, music_director)
	var track_index := 0
	for child in level.towers_on_sale_container.get_children():
		var shop := child as TowerOnSale
		if shop == null or shop.get_tower() == null:
			continue
		var track: TowerTrack
		if shop.get_tower() is Triangle:
			track = shop.tower_track if shop.tower_track != null else TRIANGLE_TRACK
		else:
			track = TRACKS[track_index % TRACKS.size()]
			track_index += 1
		_prepare_sound_players(track)
		if Config.dev_mode:
			shop.cost = 0
		elif shop.cost < 0:
			var cell := level.spawn_layer.local_to_map(shop.position)
			var tile := level.spawn_layer.get_cell_tile_data(cell)
			shop.cost = maxi(0, int(tile.get_meta("cost", 10))) if tile != null else 10
		controller.register_tower(shop, track)
	controller.register_purchase(level.exit_door.get_node("Shop"))
	_tower_controllers.append(controller)
	_level_number = number
	_current_level = level
	for child in level.get_children():
		if child is SlamEnemy:
			level.physics_ready.connect(child.setup.bind(music_director, game_rect), CONNECT_ONE_SHOT)
	world_node.add_child(level)


func _on_exit() -> void:
	var next := _level_number + 1
	if not ResourceLoader.exists(LEVEL_PATH % next, "PackedScene"):
		for sound_player in _sound_players.values():
			sound_player.stop()
		victory.emit()
		return
	_load_level(next)


func _prepare_sound_players(track: TowerTrack) -> void:
	for sound in track.sounds:
		if _sound_players.has(sound):
			continue
		var audio_player := AudioStreamPlayer.new()
		audio_player.stream = sound
		audio_player.max_polyphony = 8
		world_node.add_child(audio_player)
		_sound_players[sound] = audio_player


func _on_beat(_tact: int, beat: int) -> void:
	var sounds_to_play: Dictionary[AudioStream, bool] = {}
	for controller in _tower_controllers:
		for tower in controller.towers:
			if tower is Triangle and not tower.hit_pending:
				continue
			var sound := tower.track.sound_at(beat)
			if sound != null:
				tower.shoot()
				sounds_to_play[sound] = true

	for sound in sounds_to_play:
		_sound_players[sound].play()
