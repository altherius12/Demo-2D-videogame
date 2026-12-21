extends Area2D

@export var speed: float = 240.0
@export var lifetime: float = 2.0
@export var damage: int = 1
@export var ignore_group: StringName = &"player"
@export var is_editor_preview: bool = false
@export_group("VFX")
@export var enable_vfx: bool = false
@export var hide_bullet_sprite: bool = false
@export var vfx_primary_color: Color = Color(0.954, 0.895, 0.0, 1.0)
@export var vfx_secondary_color: Color = Color(0.714, 0.4, 0.0, 1.0)

var direction: Vector2 = Vector2.RIGHT

@onready var sprite: Sprite2D = $Sprite2D

var _trail: Line2D
var _trail_points: PackedVector2Array = PackedVector2Array()
var _glow_sprite: Sprite2D
var _trail_particles: CPUParticles2D
var _has_hit: bool = false

static var _cached_glow_tex: Texture2D
static var _cached_add_mat: CanvasItemMaterial

func _ready() -> void:
	if sprite and not sprite.texture:
		sprite.texture = _create_bullet_texture()

	if is_editor_preview:
		# Nodo de referencia visible solo en el editor; no dispara ni colisiona al iniciar el juego
		hide()
		set_physics_process(false)
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		return

	if enable_vfx:
		_setup_vfx()
	if hide_bullet_sprite and sprite:
		sprite.visible = false

	# Destruir el proyectil automáticamente después de su tiempo de vida
	get_tree().create_timer(lifetime).timeout.connect(_expire_bullet)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	if enable_vfx and _trail:
		_update_trail()

func _expire_bullet() -> void:
	if _has_hit or is_queued_for_deletion():
		return
	_has_hit = true
	_detach_trail()
	queue_free()

func _on_body_entered(body: Node) -> void:
	if _has_hit or is_queued_for_deletion():
		return
	# Evitar que colisione con quien disparó el proyectil
	if ignore_group == &"player" and body.name == "player":
		return
	if ignore_group != &"" and body.is_in_group(ignore_group):
		return
	_has_hit = true
	set_deferred("monitoring", false)
	if body.has_method("take_damage"):
		if not body.is_in_group(&"player_destructible") or ignore_group == &"player":
			body.take_damage(damage)
	if enable_vfx:
		_spawn_impact_vfx()
		_detach_trail()
	queue_free()

func _get_add_material() -> CanvasItemMaterial:
	if _cached_add_mat == null:
		_cached_add_mat = CanvasItemMaterial.new()
		_cached_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _cached_add_mat

func _setup_vfx() -> void:
	var add_mat := _get_add_material()

	if sprite and not hide_bullet_sprite:
		var base_scale := sprite.scale
		sprite.z_index = 6
		sprite.scale = base_scale * Vector2(1.45, 1.2)
		var pop_tween := create_tween()
		pop_tween.tween_property(sprite, "scale", base_scale * Vector2(1.15, 0.95), 0.08)

	_glow_sprite = Sprite2D.new()
	_glow_sprite.texture = _create_glow_texture()
	_glow_sprite.material = add_mat
	_glow_sprite.modulate = Color(vfx_primary_color.r, vfx_primary_color.g, vfx_primary_color.b, 0.9)
	_glow_sprite.scale = Vector2(0.95, 0.45) if hide_bullet_sprite else Vector2(0.95, 0.48)
	_glow_sprite.z_index = 5
	add_child(_glow_sprite)

	if hide_bullet_sprite:
		var core_sprite := Sprite2D.new()
		core_sprite.texture = _create_glow_texture()
		core_sprite.material = add_mat
		core_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		core_sprite.scale = Vector2(0.55, 0.22)
		core_sprite.z_index = 6
		add_child(core_sprite)

	_trail = Line2D.new()
	_trail.top_level = true
	_trail.z_as_relative = false
	_trail.z_index = 4
	_trail.width = 1.9
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.antialiased = false
	_trail.material = add_mat

	var grad := Gradient.new()
	grad.set_color(0, Color(vfx_secondary_color.r, vfx_secondary_color.g, vfx_secondary_color.b, 0.0))
	grad.add_point(0.55, Color(vfx_primary_color.r, vfx_primary_color.g, vfx_primary_color.b, 0.75))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.95))
	_trail.gradient = grad

	var width_curve := Curve.new()
	width_curve.add_point(Vector2(0.0, 0.15))
	width_curve.add_point(Vector2(1.0, 1.0))
	_trail.width_curve = width_curve
	add_child(_trail)

	_trail_points.append(global_position)
	_trail.points = _trail_points

	_trail_particles = CPUParticles2D.new()
	_trail_particles.z_index = 5
	_trail_particles.amount = 10
	_trail_particles.lifetime = 0.16
	_trail_particles.local_coords = false
	_trail_particles.direction = Vector2(-1, 0)
	_trail_particles.spread = 28.0
	_trail_particles.gravity = Vector2.ZERO
	_trail_particles.initial_velocity_min = 12.0
	_trail_particles.initial_velocity_max = 36.0
	_trail_particles.scale_amount_min = 1.0
	_trail_particles.scale_amount_max = 1.8
	_trail_particles.material = add_mat
	var p_grad := Gradient.new()
	p_grad.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
	p_grad.add_point(0.45, Color(vfx_primary_color.r, vfx_primary_color.g, vfx_primary_color.b, 0.8))
	p_grad.set_color(p_grad.get_point_count() - 1, Color(vfx_secondary_color.r, vfx_secondary_color.g, vfx_secondary_color.b, 0.0))
	_trail_particles.color_ramp = p_grad
	add_child(_trail_particles)

func _update_trail() -> void:
	_trail_points.append(global_position)
	while _trail_points.size() > 8:
		_trail_points.remove_at(0)
	_trail.points = _trail_points

func _detach_trail() -> void:
	if not _trail or not is_instance_valid(_trail):
		return
	var parent_node := get_parent()
	if not parent_node or not parent_node.is_inside_tree():
		return
	_trail.reparent(parent_node, true)
	var fade := _trail.create_tween()
	fade.tween_property(_trail, "modulate:a", 0.0, 0.09)
	fade.tween_callback(_trail.queue_free)
	_trail = null

func _spawn_impact_vfx() -> void:
	var parent_node := get_parent()
	if not parent_node:
		return

	var add_mat := _get_add_material()

	var impact := Node2D.new()
	impact.global_position = global_position
	impact.z_index = 20
	parent_node.add_child(impact)

	var flash := Sprite2D.new()
	flash.texture = _create_glow_texture()
	flash.material = add_mat
	flash.modulate = Color(1.0, 0.95, 0.75, 0.95)
	flash.scale = Vector2(0.55, 0.55)
	impact.add_child(flash)

	var flash_tween := impact.create_tween()
	flash_tween.set_parallel(true)
	flash_tween.tween_property(flash, "scale", Vector2(1.25, 1.25), 0.12)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.12)

	var sparks := CPUParticles2D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 10
	sparks.lifetime = 0.2
	sparks.spread = 180.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 45.0
	sparks.initial_velocity_max = 115.0
	sparks.scale_amount_min = 1.2
	sparks.scale_amount_max = 2.4
	sparks.material = add_mat

	var s_grad := Gradient.new()
	s_grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	s_grad.add_point(0.4, Color(vfx_primary_color.r, vfx_primary_color.g, vfx_primary_color.b, 0.9))
	s_grad.set_color(s_grad.get_point_count() - 1, Color(vfx_secondary_color.r, vfx_secondary_color.g, vfx_secondary_color.b, 0.0))
	sparks.color_ramp = s_grad
	impact.add_child(sparks)
	sparks.emitting = true

	var cleanup := impact.create_tween()
	cleanup.tween_interval(0.28)
	cleanup.tween_callback(impact.queue_free)

func _create_glow_texture() -> Texture2D:
	if _cached_glow_tex:
		return _cached_glow_tex
	var size := 16
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size - 1, size - 1) * 0.5
	var max_r := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(center) / max_r
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_cached_glow_tex = ImageTexture.create_from_image(img)
	return _cached_glow_tex

func _create_bullet_texture() -> Texture2D:
	if ResourceLoader.exists("res://Shooting VFX/bullet.png"):
		var loaded := load("res://Shooting VFX/bullet.png") as Texture2D
		if loaded:
			return loaded
			
	var img := Image.create(10, 5, false, Image.FORMAT_RGBA8)
	var c_black := Color8(0, 0, 0, 255)
	var c_cyan := Color8(25, 245, 255, 255)
	var c_white := Color8(255, 255, 255, 255)
	var c_pink := Color8(255, 25, 239, 255)
	var rows := [
		"..BBBBBB..",
		".BCCCCCCB.",
		"BCWWWWWWPB",
		".BCCCCCCB.",
		"..BBBBBB.."
	]
	for y in range(5):
		for x in range(10):
			var ch: String = rows[y][x]
			match ch:
				"B": img.set_pixel(x, y, c_black)
				"C": img.set_pixel(x, y, c_cyan)
				"W": img.set_pixel(x, y, c_white)
				"P": img.set_pixel(x, y, c_pink)
	return ImageTexture.create_from_image(img)
