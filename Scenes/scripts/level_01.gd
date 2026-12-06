extends Node2D

@export var banner_hold_time: float = 1.6
@export var total_enemies: int      = 10   # cuántos enemigos hay en la escena

@onready var banner_label:    Label     = _resolve_banner_label()
@onready var transition_rect: ColorRect = get_node_or_null("LevelHUD/TransitionFlash") as ColorRect

var _kills: int         = 0
var _portal: Node2D     = null
var _portal_shown: bool = false

func _resolve_banner_label() -> Label:
	for path in ["LevelHUD/BannerLabel", "LevelHUD/Level_01TEXT", "LevelHUD/Level_01"]:
		var lbl := get_node_or_null(path) as Label
		if lbl:
			return lbl
	return null

func _ready() -> void:
	# Flash de entrada
	if transition_rect:
		transition_rect.color = Color(0.1, 0.96, 1.0, 0.45)
		var flash_tween := create_tween()
		flash_tween.tween_property(transition_rect, "color:a", 0.0, 0.45)

	# Banner de nivel
	if banner_label:
		banner_label.modulate = Color.WHITE
		var banner_tween := create_tween()
		banner_tween.tween_interval(banner_hold_time)
		banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.6)

	# Buscar y ocultar el portal de salida
	_portal = get_node_or_null("%PortalExit") as Node2D
	if _portal:
		_portal.visible = false
		_portal.set_deferred("monitoring",  false)
		_portal.set_deferred("monitorable", false)

	# Registrar todos los enemigos presentes en la escena
	for child in get_children():
		if child.is_in_group("enemies"):
			_register_enemy(child)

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
