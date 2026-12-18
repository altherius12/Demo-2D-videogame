extends Area2D

@export var heal_amount: int = 20
@export var bob_amplitude: float = 2.0
@export var bob_speed: float = 4.5
@export var magnet_radius: float = 30.0
@export var magnet_speed: float = 110.0
@export var only_pickup_when_injured: bool = true

@onready var sprite: Node2D = _resolve_sprite_node()

var _base_y: float = 0.0
var _time: float = 0.0
var _collected: bool = false
var _target_player: Node2D

static var _cached_heart_tex: Texture2D
static var _cached_glow_tex: Texture2D
static var _cached_add_mat: CanvasItemMaterial

func _resolve_sprite_node() -> Node2D:
	var anim := get_node_or_null("AnimatedSprite2D") as Node2D
	if anim:
		return anim
	return get_node_or_null("Sprite2D") as Node2D

func _ready() -> void:
	z_index = 4
	if sprite is AnimatedSprite2D:
		var anim_sprite := sprite as AnimatedSprite2D
		if anim_sprite.sprite_frames:
			var anim_name: StringName = &"idle"
			if not anim_sprite.sprite_frames.has_animation(anim_name):
				var names := anim_sprite.sprite_frames.get_animation_names()
				if names.size() > 0:
					anim_name = names[0]
			if anim_sprite.sprite_frames.has_animation(anim_name):
				anim_sprite.play(anim_name)
	elif sprite is Sprite2D:
		var spr := sprite as Sprite2D
		if not spr.texture:
			spr.texture = _get_heart_texture()

	_setup_glow()
	body_entered.connect(_on_body_entered)

	# Pequeño salto visual al soltarse del enemigo
	if sprite:
		_base_y = sprite.position.y
		sprite.position.y = _base_y - 8.0
		var drop_tween := create_tween()
		drop_tween.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		drop_tween.tween_property(sprite, "position:y", _base_y, 0.35)

func _physics_process(delta: float) -> void:
	if _collected:
		return

	_time += delta * bob_speed
	if sprite and _time > 0.35 * bob_speed:
		sprite.position.y = _base_y + sin(_time) * bob_amplitude

	if not is_instance_valid(_target_player):
		_target_player = get_tree().get_first_node_in_group("player") as Node2D

	if is_instance_valid(_target_player) and magnet_radius > 0.0:
		var player_health: Variant = _target_player.get("_health")
		var player_max: Variant = _target_player.get("max_health")
		var injured: bool = typeof(player_health) == TYPE_INT and typeof(player_max) == TYPE_INT and int(player_health) < int(player_max)
		if not only_pickup_when_injured or injured:
			var col := _target_player.get_node_or_null("CollisionShape2D") as Node2D
			var target_center := col.global_position if col else (_target_player.global_position + Vector2(0, -16.0 * absf(_target_player.global_scale.y)))
			var eff_magnet := magnet_radius * maxf(maxf(absf(_target_player.global_scale.x), absf(_target_player.global_scale.y)), 1.0)
			var to_player := target_center - global_position
			var dist := to_player.length()
			if dist <= eff_magnet and dist > 0.001:
				global_position += (to_player / dist) * magnet_speed * delta
			for body in get_overlapping_bodies():
				if body == _target_player:
					_try_collect(body)
					return

func _on_body_entered(body: Node) -> void:
	_try_collect(body)

func _try_collect(body: Node) -> void:
	if _collected:
		return
	if not (body.name == "player" or body.is_in_group("player")):
		return
	if not body.has_method("heal"):
		return

	var healed: bool = bool(body.call("heal", heal_amount))
	if not healed and only_pickup_when_injured:
		return

	_collected = true
	set_deferred("monitoring", false)
	_spawn_pickup_vfx()
	queue_free()

func _setup_glow() -> void:
	if _cached_add_mat == null:
		_cached_add_mat = CanvasItemMaterial.new()
		_cached_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if _cached_glow_tex == null:
		var size := 16
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var center := Vector2(size - 1, size - 1) * 0.5
		for y in range(size):
			for x in range(size):
				var d := Vector2(x, y).distance_to(center) / 8.0
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
		_cached_glow_tex = ImageTexture.create_from_image(img)

	var glow := Sprite2D.new()
	glow.texture = _cached_glow_tex
	glow.material = _cached_add_mat
	glow.modulate = Color(0.2, 1.0, 0.45, 0.45)
	glow.scale = Vector2(1.2, 1.2)
	glow.z_index = -1
	add_child(glow)

func _spawn_pickup_vfx() -> void:
	var parent_node := get_parent()
	if not parent_node:
		return
	var sparks := CPUParticles2D.new()
	sparks.global_position = global_position
	sparks.z_index = 20
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 10
	sparks.lifetime = 0.28
	sparks.spread = 180.0
	sparks.gravity = Vector2(0, -40)
	sparks.initial_velocity_min = 25.0
	sparks.initial_velocity_max = 65.0
	sparks.scale_amount_min = 1.2
	sparks.scale_amount_max = 2.2
	if _cached_add_mat:
		sparks.material = _cached_add_mat
	var grad := Gradient.new()
	grad.set_color(0, Color(0.0, 0.83, 0.457, 1.0))
	grad.set_color(1, Color(0.2, 0.95, 0.45, 0.0))
	sparks.color_ramp = grad
	parent_node.add_child(sparks)
	sparks.emitting = true
	var cleanup := sparks.create_tween()
	cleanup.tween_interval(0.35)
	cleanup.tween_callback(sparks.queue_free)

func _get_heart_texture() -> Texture2D:
	if _cached_heart_tex:
		return _cached_heart_tex

	var img := Image.create(11, 10, false, Image.FORMAT_RGBA8)
	var c_black := Color8(12, 14, 20, 255)
	var c_green := Color8(46, 235, 95, 255)
	var c_dark := Color8(24, 155, 62, 255)
	var c_light := Color8(185, 255, 200, 255)
	var rows := [
		".BBB...BBB.",
		"BLLGB.BGGGB",
		"BLGGGBGGGDB",
		"BGGGGGGGGDB",
		"BGGGGGGGGDB",
		".BGGGGGGDB.",
		"..BGGGGDB..",
		"...BGGDB...",
		"....BGB....",
		".....B....."
	]
	for y in range(10):
		for x in range(11):
			var ch: String = rows[y][x]
			match ch:
				"B": img.set_pixel(x, y, c_black)
				"G": img.set_pixel(x, y, c_green)
				"D": img.set_pixel(x, y, c_dark)
				"L": img.set_pixel(x, y, c_light)
	_cached_heart_tex = ImageTexture.create_from_image(img)
	return _cached_heart_tex
