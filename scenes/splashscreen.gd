extends Control

const NEXT_SCENE := "res://scenes/Login.tscn"
const SPLASH_TIME := 2.5

func _ready() -> void:
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.5)
	tw.tween_interval(SPLASH_TIME)
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_go_next)

func _go_next() -> void:
	get_tree().change_scene_to_file(NEXT_SCENE)
