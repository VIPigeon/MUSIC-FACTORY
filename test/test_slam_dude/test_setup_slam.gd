extends Node2D

@onready var slam: SlamEnemy = $SlamEnemy

var music_director := MusicDirector.new()


func _ready() -> void:
	slam.setup(music_director)


func _physics_process(delta: float) -> void:
	music_director.tick(delta)
