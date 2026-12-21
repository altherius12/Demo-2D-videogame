extends StaticBody2D

signal destroyed

@export var max_health: int = 1
@export var debris_count: int = 16

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D

var _health: int = 1
var _destroyed: bool = false

static var _cached_flash_tex: Texture2D
static var _cached_add_mat: CanvasItemMaterial

func _ready() -> void:
	_health = maxi(max_health, 1)
	if not is_in_group(&"player_destructible"):
		add_to_group(&"player_destructible")

func take_damage(amount: int = 1) -> void:
	if _destroyed or amount <= 0:
		return
	_health = maxi(_health - amount, 0)
	if _health > 0:
		_play_hit_feedback()
	else:
		_destroy()

func _play_hit_feedback() -> void:
	if not sprite:
		return
	var base_pos := sprite.position
	sprite.modulate = Color(1.6, 1.35, 0.7, 1.0)
	var tw := create_tween()
	tw.tween_property(sprite, "position", base_pos + Vector2(2.0, 0.0), 0.03)
	tw.tween_property(sprite, "position", base_pos + Vector2(-2.0, 0.0), 0.03)
	tw.tween_property(sprite, "position", base_pos, 0.03)
	tw.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.1)

func _destroy() -> void:
	_destroyed = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if collision:
		collision.set_deferred("disabled", true)
	if sprite:
		sprite.visible = false
	_spawn_destroy_vfx()
	destroyed.emit()
	queue_free()

func _spawn_destroy_vfx() -> void:
	var parent_node := get_parent() if get_parent() else get_tree().current_scene
	if not parent_node:
		return

	var vfx_root := Node2D.new()
	vfx_root.global_position = global_position
	vfx_root.z_index = 10
	parent_node.add_child(vfx_root)

	# Destello breve dorado/blanco al romperse el cofre
	var flash := Sprite2D.new()
	flash.texture = _get_flash_texture()
	flash.material = _get_add_material()
	flash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	flash.modulate = Color(1.0, 0.85, 0.35, 0.9)
	flash.scale = Vector2(0.45, 0.45)
	vfx_root.add_child(flash)

	var flash_tw := vfx_root.create_tween().set_parallel(true)
	flash_tw.tween_property(flash, "scale", Vector2(1.6, 1.6), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash_tw.tween_property(flash, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_IN)

	# Fragmentos del cofre (dorado/naranja, metal gris, cerradura blanca y borde oscuro)
	var debris := CPUParticles2D.new()
	debris.emitting = false
	debris.one_shot = true
	debris.explosiveness = 0.95
	debris.amount = maxi(debris_count, 4)
	debris.lifetime = 0.55
	debris.direction = Vector2(0.0, -1.0)
	debris.spread = 180.0
	debris.gravity = Vector2(0.0, 220.0)
	debris.initial_velocity_min = 42.0
	debris.initial_velocity_max = 115.0
	debris.angular_velocity_min = -320.0
	debris.angular_velocity_max = 320.0
	debris.scale_amount_min = 2.0
	debris.scale_amount_max = 4.0
	debris.damping_min = 20.0
	debris.damping_max = 45.0

	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 0.85, 1.0])
	colors.colors = PackedColorArray([
		Color(1.0, 0.65, 0.0, 1.0),
		Color(1.0, 0.85, 0.25, 1.0),
		Color(0.55, 0.57, 0.6, 1.0),
		Color(0.96, 0.97, 0.99, 1.0),
		Color(0.1, 0.1, 0.1, 1.0),
	])
	debris.color_initial_ramp = colors

	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.95),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	debris.color_ramp = fade

	vfx_root.add_child(debris)
	debris.restart()
	debris.emitting = true

	var cleanup_tw := vfx_root.create_tween()
	cleanup_tw.tween_interval(0.7)
	cleanup_tw.tween_callback(vfx_root.queue_free)

static func _get_add_material() -> CanvasItemMaterial:
	if _cached_add_mat == null:
		_cached_add_mat = CanvasItemMaterial.new()
		_cached_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _cached_add_mat

static func _get_flash_texture() -> Texture2D:
	if _cached_flash_tex != null:
		return _cached_flash_tex
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(15.5, 15.5)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(center) / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_cached_flash_tex = ImageTexture.create_from_image(img)
	return _cached_flash_tex
