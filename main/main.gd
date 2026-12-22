class_name Main extends Node

enum GameState {
	MAIN_MENU,
	GAMEPLAY,
	VICTORY,
}

@onready var world_node := $World
@onready var gui_node := $GUI

var start_screen_scene := preload("uid://m3pmo1yhup8a")
var victory_screen_scene := preload("uid://ctnxptsonhabb")

var music_config: Array[MusicConfig]
var current_gameplay: Gameplay


func _ready() -> void:
	var start_screen := start_screen_scene.instantiate()
	start_screen.game_requested.connect(_start_game, CONNECT_ONE_SHOT)
	gui_node.add_child(start_screen)


func _start_game() -> void:
	delete_current_scene()
	current_gameplay = Gameplay.new(world_node, gui_node)
	current_gameplay.victory.connect(on_victory)
	current_gameplay.loss.connect(_restart_after_death, CONNECT_ONE_SHOT)
	current_gameplay.create_game()


func _restart_after_death() -> void:
	await get_tree().create_timer(1.0).timeout
	_start_game()


func _physics_process(delta: float) -> void:
	# _process больше под визуал и UI, так что геймплейную обработку лучше
	# в _physics_process для стабильности.
	if current_gameplay != null:
		current_gameplay.tick(delta)


func on_victory() -> void:
	delete_current_scene()
	var victory_screen := victory_screen_scene.instantiate()
	victory_screen.game_requested.connect(_start_game, CONNECT_ONE_SHOT)
	gui_node.add_child(victory_screen)
	current_gameplay = null


func delete_current_scene() -> void:
	for child in world_node.get_children():
		child.queue_free()

	for child in gui_node.get_children():
		child.queue_free()
