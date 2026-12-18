extends CharacterBody2D

signal died

@export var speed: float = 75.0
@export var stop_distance: float = 25.0
@export var min_player_distance: float = 22.0
@export var enemy_separation_radius: float = 22.0
@export var follow_offset: Vector2 = Vector2(0, -22)
@export var max_health: int = 7
@export var contact_damage: int = 20
@export var attack_cooldown: float = 0.8
@export var hover_amplitude: float = 2.0
@export var hover_speed: float = 4.5
@export var idle_animation: StringName = &"Enemy_01"
@export var sprite_faces_left: bool = false
@export var destroy_texture: Texture2D = preload("res://Animation main/Enemies/enemy_destroy_01.png")
@export var destroy_duration: float = 2.5

@export_group("Ranged Attack")
@export var enemy_bullet_scene: PackedScene = preload("res://Scenes/enemy_bullet.tscn")
@export var shoot_range: float = 150.0
@export var shoot_cooldown: float = 1.6
@export var projectile_speed: float = 135.0
@export var projectile_damage: int = 10
@export var muzzle_offset: Vector2 = Vector2(5.0, -10.0)

@export_group("Shoot VFX")
@export var shoot_vfx_enabled: bool = true
@export var shoot_vfx_primary_color: Color = Color(1.0, 0.18, 0.32, 0.95)
@export var shoot_vfx_secondary_color: Color = Color(1.0, 0.25, 0.55, 0.9)
@export var shoot_vfx_core_color: Color = Color(1.0, 0.85, 0.65, 0.95)
@export_range(0.2, 3.0, 0.05) var shoot_vfx_scale: float = 1.0
@export_range(0.05, 0.6, 0.01) var shoot_vfx_duration: float = 0.14
@export_range(0.0, 3.0, 0.1) var shoot_ring_width: float = 1.4
@export_range(0, 24, 1) var shoot_sparks_amount: int = 6
@export_range(0.0, 8.0, 0.2) var shoot_recoil_distance: float = 2.5
@export var sync_bullet_vfx_colors: bool = true

@export_group("Drops")
@export var health_drop_scene: PackedScene = preload("res://Scenes/health_pickup.tscn")
@export_range(0.0, 1.0, 0.05) var health_drop_chance: float = 1.0
@export var health_drop_amount: int = 20

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_fill: ColorRect = $HealthBarBg/HealthBarFill
@onready var hitbox: Area2D = get_node_or_null("Hitbox") as Area2D
@onready var shoot_marker: Node2D = _resolve_shoot_marker()

var _target: Node2D
var _health: int
var _hover_time: float = 0.0
var _base_sprite_y: float = 0.0
var _health_bar_width: float = 18.0
var _attack_timer: float = 0.0
var _shoot_timer: float = 0.0
var _base_sprite_scale: Vector2 = Vector2.ONE

static var _muzzle_flash_tex: Texture2D
static var _muzzle_add_mat: CanvasItemMaterial

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	_health = maxi(max_health, 1)
	_shoot_timer = randf_range(0.5, shoot_cooldown)
	add_to_group("enemies")
	if sprite:
		_base_sprite_y = sprite.position.y
		_base_sprite_scale = sprite.scale
		_play_idle_animation()
	if health_fill:
		_health_bar_width = health_fill.size.x
	_update_health_bar()
	_find_target()

func _physics_process(delta: float) -> void:
	if _attack_timer > 0.0:
		_attack_timer -= delta
	if _shoot_timer > 0.0:
		_shoot_timer -= delta

	if not is_instance_valid(_target):
		_find_target()
		if not is_instance_valid(_target):
			velocity = Vector2.ZERO
			_update_hover(delta)
			return

	var scale_factor := maxf(maxf(absf(scale.x), absf(scale.y)), 1.0)
	var eff_stop_distance := stop_distance * scale_factor
	var eff_min_distance := min_player_distance * scale_factor

	var target_pos := _get_target_position()
	var to_target := target_pos - global_position
	var distance := to_target.length()

	if distance > eff_stop_distance:
		var direction := to_target / distance
		velocity = direction * speed
	elif distance < eff_min_distance:
		# Si queda demasiado cerca del jugador, retrocede suavemente para no incrustarse
		var away_dir := (-to_target / distance) if distance > 0.001 else Vector2.RIGHT
		velocity = away_dir * speed
	else:
		velocity = Vector2.ZERO

	velocity += _get_enemy_separation()

	if sprite and absf(to_target.x) > 1.0:
		sprite.flip_h = (to_target.x > 0.0) if sprite_faces_left else (to_target.x < 0.0)

	move_and_slide()
	_try_contact_damage()
	if distance <= shoot_range and _shoot_timer <= 0.0:
		_shoot_at_target(target_pos)
	_update_hover(delta)

func _resolve_shoot_marker() -> Node2D:
	var marker := get_node_or_null("Node2D/Sprite2D/Marker2D") as Node2D
	if marker:
		return marker
	return get_node_or_null("Node2D/Sprite2D") as Node2D

func _shoot_at_target(target_pos: Vector2) -> void:
	if not enemy_bullet_scene:
		return
	var bullet := enemy_bullet_scene.instantiate() as Area2D
	if not bullet:
		return

	_shoot_timer = shoot_cooldown
	var is_flipped := sprite != null and sprite.flip_h
	var local_spawn: Vector2
	if shoot_marker:
		var rel := shoot_marker.global_position - global_position
		local_spawn = Vector2(-rel.x if is_flipped else rel.x, rel.y)
	else:
		local_spawn = Vector2(-muzzle_offset.x if is_flipped else muzzle_offset.x, muzzle_offset.y)
	var spawn_pos := global_position + local_spawn
	var shoot_dir := (target_pos - spawn_pos).normalized()
	if shoot_dir == Vector2.ZERO:
		var facing_right := is_flipped if sprite_faces_left else not is_flipped
		shoot_dir = Vector2.RIGHT if facing_right else Vector2.LEFT

	var parent_scene := get_tree().current_scene if get_tree().current_scene else get_parent()
	if not parent_scene or not parent_scene.is_inside_tree():
		bullet.queue_free()
		return
	if sync_bullet_vfx_colors:
		bullet.set("vfx_primary_color", Color(shoot_vfx_primary_color.r, shoot_vfx_primary_color.g, shoot_vfx_primary_color.b, 1.0))
		bullet.set("vfx_secondary_color", Color(shoot_vfx_secondary_color.r, shoot_vfx_secondary_color.g, shoot_vfx_secondary_color.b, 1.0))
	bullet.set("direction", shoot_dir)
	bullet.set("speed", projectile_speed)
	bullet.set("damage", projectile_damage)
	bullet.position = (parent_scene as Node2D).to_local(spawn_pos) if parent_scene is Node2D else spawn_pos
	bullet.rotation = shoot_dir.angle()
	parent_scene.add_child(bullet)

	if shoot_vfx_enabled:
		_spawn_shoot_vfx(parent_scene, spawn_pos, shoot_dir.angle())
	_play_shoot_recoil(shoot_dir)

func _spawn_shoot_vfx(parent_scene: Node, pos: Vector2, rot: float) -> void:
	if not parent_scene:
		return
	if _muzzle_add_mat == null:
		_muzzle_add_mat = CanvasItemMaterial.new()
		_muzzle_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if _muzzle_flash_tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		var center := Vector2(7.5, 7.5)
		for y in range(16):
			for x in range(16):
				var d := Vector2(x, y).distance_to(center) / 8.0
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
		_muzzle_flash_tex = ImageTexture.create_from_image(img)

	var vfx_scale := maxf(shoot_vfx_scale, 0.1)
	var vfx_dur := maxf(shoot_vfx_duration, 0.05)

	var vfx_root := Node2D.new()
	vfx_root.global_position = pos
	vfx_root.global_rotation = rot
	vfx_root.scale = Vector2.ONE * vfx_scale
	vfx_root.z_index = 18
	parent_scene.add_child(vfx_root)

	# Destello radial
	var glow := Sprite2D.new()
	glow.texture = _muzzle_flash_tex
	glow.material = _muzzle_add_mat
	glow.modulate = shoot_vfx_primary_color
	glow.scale = Vector2(1.25, 0.85)
	vfx_root.add_child(glow)

	# Chispazo direccional hacia el objetivo
	var spike := Polygon2D.new()
	spike.polygon = PackedVector2Array([
		Vector2(-1.0, -3.5),
		Vector2(11.0, 0.0),
		Vector2(-1.0, 3.5),
		Vector2(-3.0, 0.0)
	])
	spike.color = shoot_vfx_core_color
	spike.material = _muzzle_add_mat
	vfx_root.add_child(spike)

	# Anillo expansivo corto
	var ring: Line2D = null
	if shoot_ring_width > 0.0:
		ring = Line2D.new()
		var pts := PackedVector2Array()
		for i in range(13):
			var ang := (float(i) / 12.0) * TAU
			pts.append(Vector2(cos(ang), sin(ang)) * 3.5)
		ring.points = pts
		ring.width = shoot_ring_width
		ring.default_color = shoot_vfx_secondary_color
		ring.material = _muzzle_add_mat
		vfx_root.add_child(ring)

	# Chispas expulsadas al disparar
	if shoot_sparks_amount > 0:
		var sparks := CPUParticles2D.new()
		sparks.one_shot = true
		sparks.explosiveness = 1.0
		sparks.amount = shoot_sparks_amount
		sparks.lifetime = vfx_dur + 0.02
		sparks.spread = 38.0
		sparks.gravity = Vector2.ZERO
		sparks.initial_velocity_min = 38.0 * vfx_scale
		sparks.initial_velocity_max = 88.0 * vfx_scale
		sparks.scale_amount_min = 1.0 * vfx_scale
		sparks.scale_amount_max = 2.0 * vfx_scale
		sparks.material = _muzzle_add_mat
		var grad := Gradient.new()
		grad.set_color(0, Color(shoot_vfx_core_color.r, shoot_vfx_core_color.g, shoot_vfx_core_color.b, 1.0))
		grad.set_color(1, Color(shoot_vfx_primary_color.r, shoot_vfx_primary_color.g, shoot_vfx_primary_color.b, 0.0))
		sparks.color_ramp = grad
		vfx_root.add_child(sparks)
		sparks.emitting = true

	var tween := vfx_root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(glow, "scale", Vector2(1.8, 1.25), vfx_dur * 0.78)
	tween.tween_property(spike, "scale", Vector2(1.4, 0.35), vfx_dur * 0.64)
	if ring:
		tween.tween_property(ring, "scale", Vector2(2.3, 2.3), vfx_dur * 0.85)
	tween.tween_property(vfx_root, "modulate:a", 0.0, vfx_dur)
	tween.chain().tween_interval(0.06)
	tween.chain().tween_callback(vfx_root.queue_free)

func _play_shoot_recoil(shoot_dir: Vector2) -> void:
	if not sprite or shoot_recoil_distance <= 0.0:
		return
	sprite.scale = _base_sprite_scale * Vector2(1.14, 0.9)
	var recoil_tween := create_tween()
	recoil_tween.tween_property(sprite, "scale", _base_sprite_scale, 0.12)
	var gun_node := get_node_or_null("Node2D") as Node2D
	if gun_node:
		gun_node.position = -shoot_dir * shoot_recoil_distance
		var gun_tween := create_tween()
		gun_tween.tween_property(gun_node, "position", Vector2.ZERO, 0.12)

func _get_target_position() -> Vector2:
	if _target:
		var col := _target.get_node_or_null("CollisionShape2D") as Node2D
		if col and follow_offset == Vector2(0, -22):
			return col.global_position
		return _target.global_position + Vector2(follow_offset.x * absf(_target.global_scale.x), follow_offset.y * absf(_target.global_scale.y))
	return global_position

func _get_enemy_separation() -> Vector2:
	if enemy_separation_radius <= 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	var self_scale := maxf(maxf(absf(scale.x), absf(scale.y)), 1.0)
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not (other is Node2D):
			continue
		var other_node := other as Node2D
		var other_scale := maxf(maxf(absf(other_node.scale.x), absf(other_node.scale.y)), 1.0)
		var eff_radius := enemy_separation_radius * maxf(self_scale, other_scale)
		var diff := global_position - other_node.global_position
		var dist := diff.length()
		if dist > 0.001 and dist < eff_radius:
			push += (diff / dist) * ((eff_radius - dist) / eff_radius) * speed
	return push

func _try_contact_damage() -> void:
	if _attack_timer > 0.0 or not hitbox:
		return
	for body in hitbox.get_overlapping_bodies():
		if (body.name == "player" or body.is_in_group("player")) and body.has_method("take_damage"):
			body.take_damage(contact_damage)
			_attack_timer = attack_cooldown
			return

func _play_idle_animation() -> void:
	if not sprite or not sprite.sprite_frames:
		return
	if sprite.sprite_frames.has_animation(idle_animation):
		sprite.play(idle_animation)
		return
	if sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")
		return
	for anim in sprite.sprite_frames.get_animation_names():
		if anim != &"destroy" and sprite.sprite_frames.get_frame_count(anim) > 0:
			sprite.play(anim)
			return

func _update_hover(delta: float) -> void:
	if not sprite:
		return
	_hover_time += delta * hover_speed
	sprite.position.y = _base_sprite_y + sin(_hover_time) * hover_amplitude

func _find_target() -> void:
	_target = get_tree().get_first_node_in_group("player") as Node2D
	if not _target and get_tree().current_scene:
		_target = get_tree().current_scene.find_child("player", true, false) as Node2D

func _update_health_bar() -> void:
	if not health_fill:
		return
	var max_hp := float(maxi(max_health, 1))
	var ratio := clampf(float(_health) / max_hp, 0.0, 1.0)
	health_fill.size.x = _health_bar_width * ratio
	if ratio > 0.5:
		health_fill.color = Color(0.2, 0.95, 0.35, 1.0)
	elif ratio > 0.25:
		health_fill.color = Color(1.0, 0.8, 0.15, 1.0)
	else:
		health_fill.color = Color(1.0, 0.25, 0.25, 1.0)

func take_damage(amount: int = 1) -> void:
	if _health <= 0:
		return
	_health = maxi(_health - amount, 0)
	_update_health_bar()
	if sprite:
		sprite.modulate = Color(1.0, 0.35, 0.35, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)
	if _health <= 0:
		_spawn_destroy_sprite()
		_spawn_health_drop()
		died.emit()
		queue_free()

func _spawn_health_drop() -> void:
	if not health_drop_scene or randf() > health_drop_chance:
		return
	var parent_node := get_parent() if get_parent() else get_tree().current_scene
	if not parent_node:
		return
	var drop := health_drop_scene.instantiate() as Area2D
	if not drop:
		return
	drop.global_position = global_position + Vector2(0, -10)
	drop.set("heal_amount", health_drop_amount)
	parent_node.call_deferred("add_child", drop)

func _spawn_destroy_sprite() -> void:
	var tex := destroy_texture
	if not tex and ResourceLoader.exists("res://Animation main/Enemies/enemy_destroy_01.png"):
		tex = load("res://Animation main/Enemies/enemy_destroy_01.png") as Texture2D
	if not tex:
		return

	var parent_node := get_parent() if get_parent() else get_tree().current_scene
	if not parent_node:
		return

	var wreck := Sprite2D.new()
	wreck.name = "EnemyDestroySprite"
	wreck.texture = tex
	wreck.global_position = global_position
	wreck.z_index = 2
	if sprite:
		wreck.flip_h = sprite.flip_h
		wreck.scale = Vector2(sprite.scale.x * absf(scale.x), sprite.scale.y * absf(scale.y))
	parent_node.add_child(wreck)

	if destroy_duration > 0.0:
		var tween := wreck.create_tween()
		tween.tween_interval(destroy_duration)
		tween.tween_property(wreck, "modulate:a", 0.0, 0.45)
		tween.tween_callback(wreck.queue_free)
