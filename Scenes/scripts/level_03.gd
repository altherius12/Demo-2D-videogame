extends Node2D

@export var banner_hold_time: float = 1.6
@export var total_enemies: int      = 15

var _kills: int         = 0

func _ready() -> void:
	LevelBanner.setup_intro(self, banner_hold_time)

	# Registrar enemigos
	for child in get_children():
		if child.is_in_group("enemies"):
			_register_enemy(child)

	MusicManager.play_track("res://Music/Crossing_the_Midnight_Sands.mp3")

func _register_enemy(enemy: Node) -> void:
	if enemy.has_signal("died"):
		if not enemy.died.is_connected(_on_enemy_died):
			enemy.died.connect(_on_enemy_died)

func _on_enemy_died() -> void:
	_kills += 1
	if _kills >= total_enemies:
		LevelProgress.mark_completed("res://Scenes/level_03.tscn")
