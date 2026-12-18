extends Node2D

@export var banner_hold_time: float = 1.6
@export var total_enemies: int      = 16   # cuántos enemigos hay en la escena

var _kills: int         = 0
var _portal: Node2D     = null
var _portal_shown: bool = false

func _ready() -> void:
	LevelBanner.setup_intro(self, banner_hold_time)

	# Buscar y ocultar el portal de salida
	_portal = get_node_or_null("%PortalExit") as Node2D
	if _portal:
		_portal.visible = false
		_portal.set_deferred("monitoring",  false)
		_portal.set_deferred("monitorable", false)

	# Registrar todos los enemigos presentes en la escena
	var registered_count := 0
	for child in get_children():
		if child.is_in_group("enemies"):
			_register_enemy(child)
			registered_count += 1

	if registered_count > 0:
		total_enemies = registered_count
	elif not _portal_shown:
		_portal_shown = true
		_reveal_portal()

	MusicManager.play_track("res://Music/Sunset_Over_Level_Eight.mp3")

func _register_enemy(enemy: Node) -> void:
	if enemy.has_signal("died"):
		if not enemy.died.is_connected(_on_enemy_died):
			enemy.died.connect(_on_enemy_died)

func _on_enemy_died() -> void:
	_kills += 1
	if _kills >= total_enemies and not _portal_shown:
		_portal_shown = true
		_reveal_portal()

func _reveal_portal() -> void:
	if not _portal:
		return
	_portal.set_deferred("monitoring",  true)
	_portal.set_deferred("monitorable", true)
	_portal.visible  = true
	_portal.modulate = Color(1, 1, 1, 0)

	var tween := create_tween()
	tween.tween_property(_portal, "modulate:a", 1.0, 0.7).set_ease(Tween.EASE_OUT)
