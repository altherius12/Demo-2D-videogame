extends Node2D

@export var enemy_scene: PackedScene        = preload("res://Scenes/enemy.tscn")
@export var max_enemies: int                = 2
@export var respawn_delay: float            = 2.0
@export var spawn_distance_x: float        = 110.0
@export var spawn_offset_y_range: Vector2  = Vector2(-45.0, 10.0)
@export var arena_bounds: Rect2            = Rect2(-116.0, -148.0, 216.0, 168.0)
@export var bg_frame_duration: float       = 0.2
@export var banner_hold_time: float        = 1.6

const MEADOW_FRAMES: Array[Texture2D] = [
	preload("res://Backgrounds/meadow_frame1.png"),
	preload("res://Backgrounds/meadow_frame2.png"),
]

# Nodo del portal que ya existe en la escena (asignar en el editor o por unique_id)
@onready var _portal: Node2D = get_node_or_null("%Portal") as Node2D
@onready var _meadow_bg: Sprite2D = get_node_or_null("MeadowBG") as Sprite2D

var _kills: int         = 0        # cuántos enemigos se han matado en total
var _active: int        = 0        # enemigos vivos ahora mismo
var _portal_shown: bool = false    # para no mostrarlo más de una vez
var _use_respawn: bool  = false
var _bg_timer: float    = 0.0
var _bg_frame: int      = 0

func _ready() -> void:
	randomize()
	LevelBanner.setup_intro(self, banner_hold_time)
	MusicManager.play_track("res://Music/Vector_Pursuit.ogg")

	# Ocultar el portal al iniciar — aparecerá cuando se maten todos los enemigos
	if _portal:
		_portal.visible  = false
		_portal.set_deferred("monitoring", false)
		_portal.set_deferred("monitorable", false)

	# Registrar enemigos que ya existan en la escena (puestos en el editor)
	var existing := 0
	for child in get_children():
		if child.is_in_group("enemies"):
			_register_enemy(child)
			existing += 1
			_active  += 1

	if existing > 0:
		max_enemies = existing
		_use_respawn = false
	else:
		_use_respawn = true
		# Completar hasta max_enemies solo si no hay enemigos colocados en el editor
		for _i in range(maxi(0, max_enemies - existing)):
			_spawn_enemy()

func _process(delta: float) -> void:
	if _meadow_bg and MEADOW_FRAMES.size() > 1:
		_bg_timer += delta
		if _bg_timer >= bg_frame_duration:
			_bg_timer -= bg_frame_duration
			_bg_frame = (_bg_frame + 1) % MEADOW_FRAMES.size()
			_meadow_bg.texture = MEADOW_FRAMES[_bg_frame]

# ─────────────────────────────────────────────────────────────────────────────

func _register_enemy(enemy: Node) -> void:
	if enemy.has_signal("died"):
		if not enemy.died.is_connected(_on_enemy_died):
			enemy.died.connect(_on_enemy_died)
	elif not enemy.tree_exited.is_connected(_on_enemy_died):
		enemy.tree_exited.connect(_on_enemy_died)

func _on_enemy_died() -> void:
	if not is_inside_tree():
		return
	_kills  += 1
	_active  = maxi(_active - 1, 0)

	# ¿Se han matado todos los enemigos del nivel?
	if _kills >= max_enemies and not _portal_shown:
		_portal_shown = true
		_reveal_portal()
		return   # no hay más respawn después de completar el nivel

	# Respawn normal solo si se están generando enemigos dinámicamente
	if _use_respawn and not _portal_shown:
		var timer := get_tree().create_timer(respawn_delay)
		timer.timeout.connect(_on_respawn_timeout)

func _on_respawn_timeout() -> void:
	if not is_inside_tree() or _portal_shown:
		return
	if _active < max_enemies:
		_spawn_enemy()

func _spawn_enemy() -> void:
	if not enemy_scene:
		return
	var enemy := enemy_scene.instantiate() as Node2D
	if not enemy:
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var center := player.global_position if player else global_position
	var side := -1.0 if randf() < 0.5 else 1.0
	if center.x - spawn_distance_x < arena_bounds.position.x:
		side = 1.0
	elif center.x + spawn_distance_x > arena_bounds.end.x:
		side = -1.0
	var offset_y     := randf_range(spawn_offset_y_range.x, spawn_offset_y_range.y)
	var spawn_x      := clampf(center.x + side * spawn_distance_x, arena_bounds.position.x, arena_bounds.end.x)
	var spawn_y      := clampf(center.y + offset_y, arena_bounds.position.y, arena_bounds.end.y)
	enemy.global_position = Vector2(spawn_x, spawn_y)

	add_child(enemy)
	_register_enemy(enemy)
	_active += 1

# ─────────────────────────────────────────────────────────────────────────────

func _reveal_portal() -> void:
	if not _portal:
		return

	# Reactivar colisiones y hacer visible el portal
	_portal.set_deferred("monitoring",   true)
	_portal.set_deferred("monitorable",  true)
	_portal.visible  = true
	_portal.modulate = Color(1, 1, 1, 0)   # empieza transparente

	# Fade-in suave del portal
	var tween := create_tween()
	tween.tween_property(_portal, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT)
