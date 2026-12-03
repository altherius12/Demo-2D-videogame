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
var _hit_flash_material: ShaderMaterial
var _flash_tween: Tween

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	_health = maxi(max_health, 1)
	_shoot_timer = randf_range(0.5, shoot_cooldown)
	add_to_group("enemies")
	if sprite:
		_base_sprite_y = sprite.position.y
		_hit_flash_material = HitFlash.attach(sprite)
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

	var target_pos := _target.global_position + follow_offset
	var to_target := target_pos - global_position
	var distance := to_target.length()

	if distance > stop_distance:
		var direction := to_target / distance
		velocity = direction * speed
	elif distance < min_player_distance:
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
	parent_scene.add_child(bullet)
	bullet.global_position = spawn_pos
	bullet.global_rotation = shoot_dir.angle()
	bullet.set("direction", shoot_dir)
	bullet.set("speed", projectile_speed)
	bullet.set("damage", projectile_damage)

func _get_enemy_separation() -> Vector2:
	if enemy_separation_radius <= 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not (other is Node2D):
			continue
		var diff := global_position - (other as Node2D).global_position
		var dist := diff.length()
		if dist > 0.001 and dist < enemy_separation_radius:
			push += (diff / dist) * ((enemy_separation_radius - dist) / enemy_separation_radius) * speed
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
		_flash_tween = HitFlash.play(self, sprite, _hit_flash_material, _flash_tween, Color(1.0, 0.1, 0.1, 1.0), 0.95, 0.25)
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
		wreck.scale = sprite.scale
	parent_node.add_child(wreck)

	if destroy_duration > 0.0:
		var tween := wreck.create_tween()
		tween.tween_interval(destroy_duration)
		tween.tween_property(wreck, "modulate:a", 0.0, 0.45)
		tween.tween_callback(wreck.queue_free)
