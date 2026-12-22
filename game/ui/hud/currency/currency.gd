class_name HUDCurrency extends Control

@onready var count_labels := [
	$HBoxContainer/Container/Count,
	$HBoxContainer/Container/Count2,
	$HBoxContainer/Container/Count3,
	$HBoxContainer/Container/Count4,
]


func show_currency(count: int) -> void:
	for label in count_labels:
		label.text = str(count)
