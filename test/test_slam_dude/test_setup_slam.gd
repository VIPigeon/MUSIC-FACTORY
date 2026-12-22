extends Node2D

@onready var slam: SlamEnemy = $SlamEnemy

var music_director := MusicDirector.new()


func _ready() -> void:
	var level := get_parent() as LevelRoot
	var game_rect := Rect2(
		Vector2.ZERO,
		Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"),
		),
	)
	level.physics_ready.connect(slam.setup.bind(music_director, game_rect), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	music_director.tick(delta)
