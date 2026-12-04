extends Node2D

@export var banner_hold_time: float = 1.6
@export var total_enemies: int      = 15

@onready var banner_label:    Label     = get_node_or_null("LevelHUD/BannerLabel")     as Label
@onready var transition_rect: ColorRect = get_node_or_null("LevelHUD/TransitionFlash") as ColorRect

var _kills: int         = 0

func _ready() -> void:
	# Flash de entrada
	if transition_rect:
		transition_rect.color = Color(0.1, 0.96, 1.0, 0.45)
		var flash_tween := create_tween()
		flash_tween.tween_property(transition_rect, "color:a", 0.0, 0.45)

	# Banner
	if banner_label:
		banner_label.modulate = Color.WHITE
		var banner_tween := create_tween()
		banner_tween.tween_interval(banner_hold_time)
		banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.6)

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
