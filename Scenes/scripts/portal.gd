extends Area2D

@export_file("*.tscn") var target_scene_path: String = "res://Scenes/level_01.tscn"
@export var pulse_amplitude: float = 1.5
@export var pulse_speed: float = 3.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _is_transitioning: bool = false
var _time: float = 0.0
var _base_y: float = 0.0

func _ready() -> void:
	if sprite:
		_base_y = sprite.position.y
		sprite.play(&"idle")
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if sprite and pulse_amplitude > 0.0:
		_time += delta * pulse_speed
		sprite.position.y = _base_y + sin(_time) * pulse_amplitude

func _on_body_entered(body: Node) -> void:
	if _is_transitioning:
		return
	if not (body.name == "player" or body.is_in_group("player")):
		return
	if target_scene_path.is_empty() or not ResourceLoader.exists(target_scene_path):
		push_warning("Portal: escena destino no encontrada: %s" % target_scene_path)
		return

	_is_transitioning = true
	set_deferred("monitoring", false)
	LevelProgress.unlock_for_scene(target_scene_path)
	get_tree().call_deferred("change_scene_to_file", target_scene_path)
