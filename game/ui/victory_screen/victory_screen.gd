extends Control

signal game_requested


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Z or event.keycode == KEY_Z:
			game_requested.emit()
