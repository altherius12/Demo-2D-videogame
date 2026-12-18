extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)
signal died

@export var speed: float = 150.0
@export var max_walk_frames: int = 0

@export_group("Top-Down Animations")
@export var down_animation: StringName = &"Top_Down"
@export var up_animation: StringName = &"Top_Up"
@export var right_input_animation: StringName = &"Top_Left"
@export var left_input_animation: StringName = &"Top_Right"

@export_group("Health Settings")
@export var max_health: int = 100
@export var invulnerability_time: float = 0.6

@export_group("Weapon Settings")
@export_enum("Revolver", "Submachine", "Shotgun") var starting_weapon: int = 1
@export var bullet_scene: PackedScene = preload("res://Scenes/bullet.tscn")
@export var fire_rate: float = 0.11
@export var bullet_speed: float = 340.0
@export var bullet_damage: int = 1
@export_range(0.2, 2.0, 0.1) var aim_sensitivity: float = 1.0

const WEAPON_CONFIGS := [
	{
		"name": "Revolver",
		"texture_path": "res://weapon.png",
		"fire_rate": 0.55,
		"bullet_speed": 240.0,
		"damage": 4,
		"recoil": 2.4,
		"barrel_tip_px": Vector2(13.0, -4.0),
		"muzzle_offset": Vector2(13.1, 3.8),
		"enable_vfx": false,
		"hide_bullet_sprite": false,
	},
	{
		"name": "Submachine",
		"texture_path": "res://Weapons/Submachine_gun_01.png",
		"fire_rate": 0.11,
		"bullet_speed": 340.0,
		"damage": 1,
		"recoil": 1.8,
		"barrel_tip_px": Vector2(13.0, -4.5),
		"muzzle_offset": Vector2(12.5, 3.5),
		"enable_vfx": true,
		"hide_bullet_sprite": true,
	},
	{
		"name": "Shotgun",
		"texture_path": "res://Weapons/Shotgun_01.png",
		"fire_rate": 0.78,
		"bullet_speed": 310.0,
		"damage": 2,
		"pellet_count": 5,
		"spread_degrees": 24.0,
		"bullet_lifetime": 0.42,
		"recoil": 3.8,
		"barrel_tip_px": Vector2(15.0, -3.0),
		"muzzle_offset": Vector2(14.5, 2.6),
		"enable_vfx": true,
		"hide_bullet_sprite": false,
		"vfx_primary_color": Color(1.0, 0.72, 0.15, 1.0),
		"vfx_secondary_color": Color(1.0, 0.1, 0.94, 1.0),
	},
]

const REVOLVER_SFX: AudioStream = preload("res://SFX/revolver_shot.wav")
const SUBMACHINE_SFX: AudioStream = preload("res://SFX/submachine_shot.wav")
const SHOTGUN_SFX: AudioStream = preload("res://SFX/shotgun_shot.wav")

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar_bg: Control = get_node_or_null("HUD/HealthBarBg") as Control
@onready var health_fill: ColorRect = get_node_or_null("HUD/HealthBarBg/HealthBarFill") as ColorRect
@onready var health_label: Label = get_node_or_null("HUD/HealthBarBg/HealthLabel") as Label
@onready var crosshair: Sprite2D = get_node_or_null("Crosshair") as Sprite2D
@onready var mobile_controls: CanvasLayer = get_node_or_null("MobileControls") as CanvasLayer

var weapon_pivot: Node2D
var weapon_sprite: Sprite2D
var weapon_sprites: Array[Sprite2D] = []
var weapon_base_positions: Array[Vector2] = []
var weapon_muzzles: Array[Marker2D] = []
var weapon_muzzle_base_positions: Array[Vector2] = []
var muzzle: Marker2D

var _is_resetting_frame: bool = false
var _current_facing_animation: StringName = &"Top_Down"
var _fire_cooldown: float = 0.0
var _weapon_base_pos: Vector2 = Vector2(6.0, 5.0)
var _current_weapon_index: int = 1
var _muzzle_offset: Vector2 = Vector2(12.5, 4.2)
var _revolver_sfx_player: AudioStreamPlayer = null
var _submachine_sfx_player: AudioStreamPlayer = null
var _shotgun_sfx_player: AudioStreamPlayer = null
var _health: int = 100
var _invulnerability_timer: float = 0.0
var _health_bar_width: float = 194.0
var _is_dead: bool = false
var _crosshair_base_scale: Vector2 = Vector2(0.5, 0.5)
var _hit_flash_material: ShaderMaterial
var _flash_tween: Tween
var _using_gamepad_aim: bool = false
var _has_gamepad_aim_dir: bool = false
var _gamepad_aim_dir: Vector2 = Vector2.RIGHT
var _gamepad_aim_distance: float = 48.0

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	_health = maxi(max_health, 1)
	_load_aim_sensitivity()
	if health_bar_bg:
		health_bar_bg.visible = true
	if health_fill:
		_health_bar_width = health_fill.size.x
	_update_health_bar()
	if mobile_controls:
		if mobile_controls.has_signal("swap_weapon_requested"):
			mobile_controls.swap_weapon_requested.connect(_toggle_weapon)
		if mobile_controls.has_signal("select_weapon_requested"):
			mobile_controls.select_weapon_requested.connect(_equip_weapon)
	_setup_weapon()
	if crosshair:
		_crosshair_base_scale = crosshair.scale
		crosshair.global_position = _get_aim_target_position()
	if DisplayServer.get_name() != "headless" and not DisplayServer.is_touchscreen_available():
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if animated_sprite:
		_setup_hit_flash_shader()
		if not animated_sprite.frame_changed.is_connected(_on_frame_changed):
			animated_sprite.frame_changed.connect(_on_frame_changed)
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(animated_sprite.animation):
			_current_facing_animation = animated_sprite.animation
		else:
			_current_facing_animation = down_animation
		_play_animation(_current_facing_animation, false)

func _exit_tree() -> void:
	for sfx_player in [_revolver_sfx_player, _submachine_sfx_player, _shotgun_sfx_player]:
		if sfx_player:
			sfx_player.stop()
			sfx_player.stream = null
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _process(delta: float) -> void:
	if crosshair:
		crosshair.global_position = _get_aim_target_position()
		crosshair.scale = crosshair.scale.lerp(_crosshair_base_scale, minf(delta * 18.0, 1.0))

func _physics_process(delta: float) -> void:
	if _invulnerability_timer > 0.0:
		_invulnerability_timer -= delta
	if _is_dead:
		return
	var input_vector := Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.2)
	if input_vector == Vector2.ZERO:
		var kb_x := (-1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0) + (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0)
		var kb_y := (-1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0) + (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
		input_vector = Vector2(kb_x, kb_y)
		if input_vector.length() > 1.0:
			input_vector = input_vector.normalized()
	var move_x := input_vector.x
	var move_y := input_vector.y

	if input_vector == Vector2.ZERO and mobile_controls and mobile_controls.get("is_touch_moving"):
		input_vector = mobile_controls.get("move_vector")
		move_x = input_vector.x
		move_y = input_vector.y

	velocity = input_vector * speed

	if input_vector != Vector2.ZERO:
		if absf(move_y) >= absf(move_x):
			_current_facing_animation = down_animation if move_y > 0.0 else up_animation
		else:
			_current_facing_animation = right_input_animation if move_x > 0.0 else left_input_animation

	if animated_sprite:
		animated_sprite.flip_h = false
		_play_animation(_current_facing_animation, false)

	move_and_slide()
	_update_gamepad_aim(input_vector, delta)
	_update_weapon(delta)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared() > 2.0:
		_using_gamepad_aim = false
	elif (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25):
		if not _using_gamepad_aim:
			_using_gamepad_aim = true
			if not _has_gamepad_aim_dir:
				_gamepad_aim_dir = _get_facing_vector()

func _unhandled_input(event: InputEvent) -> void:
	if _is_dead:
		return
	if event.is_action_pressed("swap_weapon"):
		_toggle_weapon()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_1:
			_equip_weapon(0)
		KEY_2:
			_equip_weapon(1)
		KEY_3:
			_equip_weapon(2)
		KEY_Q:
			_toggle_weapon()

func _toggle_weapon() -> void:
	_equip_weapon((_current_weapon_index + 1) % WEAPON_CONFIGS.size())

func _setup_weapon() -> void:
	weapon_pivot = get_node_or_null("WeaponPivot") as Node2D
	if not weapon_pivot:
		weapon_pivot = Node2D.new()
		weapon_pivot.name = "WeaponPivot"
		weapon_pivot.position = Vector2(0, -22)
		add_child(weapon_pivot)

	weapon_sprites.clear()
	weapon_base_positions.clear()
	weapon_muzzles.clear()
	weapon_muzzle_base_positions.clear()
	var shared_muzzle := weapon_pivot.get_node_or_null("Muzzle") as Marker2D
	for cfg in WEAPON_CONFIGS:
		var node_name: String = cfg["name"]
		var tex_path: String = cfg["texture_path"]
		var node := weapon_pivot.get_node_or_null(node_name) as Sprite2D
		if not node:
			node = Sprite2D.new()
			node.name = node_name
			node.position = _weapon_base_pos
			weapon_pivot.add_child(node)
		if not node.texture and ResourceLoader.exists(tex_path):
			var loaded := load(tex_path) as Texture2D
			if loaded:
				node.texture = loaded
		if not node.texture:
			node.texture = _create_weapon_texture()
		weapon_sprites.append(node)
		weapon_base_positions.append(node.position)

		var weapon_muzzle := node.get_node_or_null("Muzzle") as Marker2D
		if weapon_muzzle:
			weapon_muzzles.append(weapon_muzzle)
			weapon_muzzle_base_positions.append(weapon_muzzle.position)
		else:
			if not shared_muzzle:
				shared_muzzle = Marker2D.new()
				shared_muzzle.name = "Muzzle"
				weapon_pivot.add_child(shared_muzzle)
			var fallback_offset: Vector2 = cfg["muzzle_offset"]
			if cfg.has("barrel_tip_px"):
				var tip_px: Vector2 = cfg["barrel_tip_px"]
				fallback_offset = node.position + Vector2(tip_px.x * absf(node.scale.x), tip_px.y * absf(node.scale.y))
			weapon_muzzles.append(shared_muzzle)
			weapon_muzzle_base_positions.append(fallback_offset)

	_equip_weapon(starting_weapon)

func _equip_weapon(index: int) -> void:
	var clamped_idx := clampi(index, 0, WEAPON_CONFIGS.size() - 1)
	_current_weapon_index = clamped_idx
	var cfg: Dictionary = WEAPON_CONFIGS[clamped_idx]
	fire_rate = cfg["fire_rate"]
	bullet_speed = cfg["bullet_speed"]
	bullet_damage = cfg["damage"]

	for i in range(weapon_sprites.size()):
		var node := weapon_sprites[i]
		var base_pos: Vector2 = weapon_base_positions[i] if i < weapon_base_positions.size() else _weapon_base_pos
		node.visible = (i == clamped_idx)
		node.position = base_pos
		if i == clamped_idx:
			weapon_sprite = node
			_weapon_base_pos = base_pos

	muzzle = weapon_muzzles[clamped_idx] if clamped_idx < weapon_muzzles.size() else weapon_pivot.get_node_or_null("Muzzle") as Marker2D
	_muzzle_offset = weapon_muzzle_base_positions[clamped_idx] if clamped_idx < weapon_muzzle_base_positions.size() else cfg["muzzle_offset"]

	if muzzle:
		muzzle.position = _muzzle_offset
	if mobile_controls and mobile_controls.has_method("set_weapon_label"):
		mobile_controls.set_weapon_label(cfg["name"])

func _get_facing_vector() -> Vector2:
	match _current_facing_animation:
		up_animation:
			return Vector2.UP
		down_animation:
			return Vector2.DOWN
		left_input_animation:
			return Vector2.LEFT
		right_input_animation:
			return Vector2.RIGHT
	return Vector2.RIGHT

func _load_aim_sensitivity() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://controls_settings.cfg") == OK:
		set_aim_sensitivity(float(cfg.get_value("controls", "aim_sensitivity", 1.0)))

func set_aim_sensitivity(value: float) -> void:
	aim_sensitivity = clampf(value, 0.2, 2.0)

func _update_gamepad_aim(move_input: Vector2, delta: float) -> void:
	var stick_aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.22)
	if stick_aim.length() > 0.0:
		var target_dir := stick_aim.normalized()
		if not _has_gamepad_aim_dir or not _using_gamepad_aim:
			_gamepad_aim_dir = target_dir
		else:
			var max_step := delta * 14.0 * clampf(aim_sensitivity, 0.2, 2.0)
			var next_angle := rotate_toward(_gamepad_aim_dir.angle(), target_dir.angle(), max_step)
			_gamepad_aim_dir = Vector2.RIGHT.rotated(next_angle)
		_gamepad_aim_distance = 48.0 * clampf(0.85 + stick_aim.length() * 0.25 * aim_sensitivity, 0.75, 1.35)
		_has_gamepad_aim_dir = true
		_using_gamepad_aim = true
	elif _using_gamepad_aim and not _has_gamepad_aim_dir and move_input.length() > 0.2:
		_gamepad_aim_dir = move_input.normalized()

func _get_aim_target_position() -> Vector2:
	if mobile_controls and mobile_controls.get("is_touch_aiming"):
		var aim_dir: Vector2 = mobile_controls.get("aim_direction")
		if aim_dir != Vector2.ZERO:
			var origin := weapon_pivot.global_position if weapon_pivot else global_position
			return origin + aim_dir * 45.0
	if _using_gamepad_aim and _gamepad_aim_dir != Vector2.ZERO:
		var origin := weapon_pivot.global_position if weapon_pivot else global_position
		return origin + _gamepad_aim_dir * _gamepad_aim_distance
	return get_global_mouse_position()

func _update_weapon(delta: float) -> void:
	if not weapon_pivot:
		return

	if _fire_cooldown > 0.0:
		_fire_cooldown -= delta

	# Apuntar el arma hacia el cursor del ratón o joystick táctil derecho
	weapon_pivot.look_at(_get_aim_target_position())

	# Voltear verticalmente el sprite del arma al apuntar hacia la izquierda
	if weapon_sprite:
		var aiming_left := cos(weapon_pivot.rotation) < 0.0
		weapon_sprite.flip_v = aiming_left
		weapon_sprite.position.y = -_weapon_base_pos.y if aiming_left else _weapon_base_pos.y
		if muzzle:
			muzzle.position.x = _muzzle_offset.x
			muzzle.position.y = -_muzzle_offset.y if aiming_left else _muzzle_offset.y
		# Recuperar suavemente la posición tras el retroceso del disparo
		weapon_sprite.position.x = move_toward(weapon_sprite.position.x, _weapon_base_pos.x, 35.0 * delta)

	var touch_shoot: bool = mobile_controls != null and bool(mobile_controls.get("wants_shoot"))
	var touch_busy: bool = mobile_controls != null and mobile_controls.has_method("is_touch_active") and bool(mobile_controls.call("is_touch_active"))
	var pointer_on_weapon_ui: bool = mobile_controls != null and mobile_controls.has_method("is_pointer_over_weapon_buttons") and bool(mobile_controls.call("is_pointer_over_weapon_buttons"))
	var pointer_on_ui_button: bool = get_viewport().gui_get_hovered_control() is BaseButton
	var desktop_shoot: bool = (not touch_busy and not pointer_on_weapon_ui and not pointer_on_ui_button and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) \
		or Input.is_action_pressed("shoot") \
		or Input.is_physical_key_pressed(KEY_SPACE)

	if (touch_shoot or desktop_shoot) and _fire_cooldown <= 0.0:
		_shoot()

func _shoot() -> void:
	if not bullet_scene or not muzzle or not weapon_pivot:
		return

	_fire_cooldown = fire_rate

	var base_angle := weapon_pivot.global_rotation
	var cfg: Dictionary = WEAPON_CONFIGS[_current_weapon_index]
	var pellet_count := maxi(int(cfg.get("pellet_count", 1)), 1)
	var spread_rad := deg_to_rad(float(cfg.get("spread_degrees", 0.0)))
	var use_vfx: bool = bool(cfg.get("enable_vfx", false))
	var hide_bullet_tex: bool = bool(cfg.get("hide_bullet_sprite", false))
	var parent_scene := get_tree().current_scene if get_tree().current_scene else get_parent()

	for i in range(pellet_count):
		var bullet := bullet_scene.instantiate() as Area2D
		if not bullet:
			continue

		var angle_offset := 0.0
		if pellet_count > 1 and spread_rad > 0.0:
			var t := float(i) / float(pellet_count - 1) - 0.5
			angle_offset = t * spread_rad + randf_range(-0.025, 0.025)

		var pellet_angle := base_angle + angle_offset
		var shoot_dir := Vector2.RIGHT.rotated(pellet_angle)
		bullet.position = (parent_scene as Node2D).to_local(muzzle.global_position) if parent_scene is Node2D else muzzle.global_position
		bullet.rotation = pellet_angle
		bullet.set("direction", shoot_dir)
		bullet.set("speed", bullet_speed)
		bullet.set("damage", bullet_damage)
		bullet.set("enable_vfx", use_vfx)
		bullet.set("hide_bullet_sprite", hide_bullet_tex)
		if cfg.has("bullet_lifetime"):
			bullet.set("lifetime", float(cfg["bullet_lifetime"]))
		if cfg.has("vfx_primary_color"):
			bullet.set("vfx_primary_color", cfg["vfx_primary_color"])
		if cfg.has("vfx_secondary_color"):
			bullet.set("vfx_secondary_color", cfg["vfx_secondary_color"])

		parent_scene.add_child(bullet)

	if use_vfx:
		_spawn_muzzle_flash(parent_scene, muzzle.global_position, base_angle)

	if _current_weapon_index == 0:
		_play_revolver_sfx()
	elif _current_weapon_index == 1:
		_play_submachine_sfx()
	elif _current_weapon_index == 2:
		_play_shotgun_sfx()

	# Efecto de retroceso (recoil) en el arma y pulso en el crosshair al disparar
	if weapon_sprite:
		weapon_sprite.position.x = _weapon_base_pos.x - float(cfg.get("recoil", 2.4))
	if crosshair:
		crosshair.scale = _crosshair_base_scale * 1.35

var _muzzle_flash_tex: Texture2D
var _muzzle_add_mat: CanvasItemMaterial

func _ensure_sfx_player(sfx_player: AudioStreamPlayer, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	if not sfx_player:
		sfx_player = AudioStreamPlayer.new()
		sfx_player.stream = stream
		sfx_player.volume_db = volume_db
		add_child(sfx_player)
	return sfx_player

func _play_revolver_sfx() -> void:
	_revolver_sfx_player = _ensure_sfx_player(_revolver_sfx_player, REVOLVER_SFX, -4.0)
	_revolver_sfx_player.play()

func _play_submachine_sfx() -> void:
	_submachine_sfx_player = _ensure_sfx_player(_submachine_sfx_player, SUBMACHINE_SFX, -7.0)
	_submachine_sfx_player.pitch_scale = randf_range(0.96, 1.04)
	_submachine_sfx_player.play()

func _play_shotgun_sfx() -> void:
	_shotgun_sfx_player = _ensure_sfx_player(_shotgun_sfx_player, SHOTGUN_SFX, -3.5)
	_shotgun_sfx_player.pitch_scale = randf_range(0.97, 1.03)
	_shotgun_sfx_player.play()

func _spawn_muzzle_flash(parent_scene: Node, pos: Vector2, rot: float) -> void:
	if _muzzle_add_mat == null:
		_muzzle_add_mat = CanvasItemMaterial.new()
		_muzzle_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if _muzzle_flash_tex == null:
		var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		var center := Vector2(5.5, 5.5)
		for y in range(12):
			for x in range(12):
				var d := Vector2(x, y).distance_to(center) / 6.0
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
		_muzzle_flash_tex = ImageTexture.create_from_image(img)

	var flash_root := Node2D.new()
	flash_root.global_position = pos
	flash_root.global_rotation = rot
	flash_root.z_index = 25
	parent_scene.add_child(flash_root)

	var core := Sprite2D.new()
	core.texture = _muzzle_flash_tex
	core.material = _muzzle_add_mat
	core.modulate = Color(0.55, 0.98, 1.0, 0.95)
	core.scale = Vector2(1.1, 0.65)
	core.position = Vector2(2.0, 0.0)
	flash_root.add_child(core)

	var flare := Polygon2D.new()
	flare.polygon = PackedVector2Array([
		Vector2(0.0, -2.5),
		Vector2(9.0, 0.0),
		Vector2(0.0, 2.5),
		Vector2(-1.5, 0.0)
	])
	flare.color = Color(1.0, 0.96, 0.8, 0.95)
	flare.material = _muzzle_add_mat
	flash_root.add_child(flare)

	var tween := flash_root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash_root, "scale", Vector2(1.35, 0.55), 0.065)
	tween.tween_property(flash_root, "modulate:a", 0.0, 0.065)
	tween.chain().tween_callback(flash_root.queue_free)

func _create_weapon_texture() -> Texture2D:
	if ResourceLoader.exists("res://weapon.png"):
		var loaded := load("res://weapon.png") as Texture2D
		if loaded:
			return loaded

	var img := Image.create(18, 9, false, Image.FORMAT_RGBA8)
	var c_black := Color8(0, 0, 0, 255)
	var c_metal := Color8(138, 111, 48, 255)
	var c_cyan := Color8(25, 245, 255, 255)
	var c_pink := Color8(255, 25, 239, 255)
	var rows := [
		"....BBBBBBBBBB....",
		"...BMMMMMMMMMMBB..",
		"..BMCCCCCCCCCCMMB.",
		"..BMMBBBBBBBBMMCPB",
		"..BMMMMMMMMMMMMCPB",
		"...BBBBMMMMBBBBBB.",
		"....BMMM..BMB.....",
		"...BMMB....BB.....",
		"...BBB............"
	]
	for y in range(9):
		for x in range(18):
			var ch: String = rows[y][x]
			match ch:
				"B": img.set_pixel(x, y, c_black)
				"M": img.set_pixel(x, y, c_metal)
				"C": img.set_pixel(x, y, c_cyan)
				"P": img.set_pixel(x, y, c_pink)
	return ImageTexture.create_from_image(img)

func _play_animation(anim_to_play: StringName, preserve_frame: bool) -> void:
	if anim_to_play == &"" or not animated_sprite or not animated_sprite.sprite_frames:
		return
	if not animated_sprite.sprite_frames.has_animation(anim_to_play):
		return

	if animated_sprite.animation != anim_to_play:
		var prev_frame := animated_sprite.frame
		var prev_progress := animated_sprite.frame_progress
		animated_sprite.play(anim_to_play)
		if preserve_frame:
			var frame_count := animated_sprite.sprite_frames.get_frame_count(anim_to_play)
			if frame_count > 0:
				animated_sprite.set_frame_and_progress(prev_frame % frame_count, prev_progress)
	elif not animated_sprite.is_playing():
		animated_sprite.play(anim_to_play)

func _on_frame_changed() -> void:
	if _is_resetting_frame or not animated_sprite:
		return

	if velocity.x != 0.0 and max_walk_frames > 0 and animated_sprite.frame >= max_walk_frames:
		_is_resetting_frame = true
		animated_sprite.frame = 0
		_is_resetting_frame = false

func take_damage(amount: int = 20) -> void:
	if _is_dead or _invulnerability_timer > 0.0 or amount <= 0:
		return

	_health = maxi(_health - amount, 0)
	_invulnerability_timer = invulnerability_time
	health_changed.emit(_health, max_health)
	_update_health_bar()

	_flash_sprite(Color(1.0, 0.1, 0.1, 1.0), 0.95, 0.4)

	if _health <= 0:
		_die()

func heal(amount: int = 20) -> bool:
	var max_hp := maxi(max_health, 1)
	if _is_dead or amount <= 0 or _health >= max_hp:
		return false

	_health = mini(_health + amount, max_hp)
	health_changed.emit(_health, max_hp)
	_update_health_bar()
	_flash_sprite(Color(0.25, 1.0, 0.45, 1.0), 0.85, 0.28)

	return true

func _setup_hit_flash_shader() -> void:
	if not animated_sprite or _hit_flash_material:
		return
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec4 flash_color : source_color = vec4(1.0, 0.1, 0.1, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float lum = max(tex.r, max(tex.g, tex.b));
	float mask = smoothstep(0.08, 0.35, lum) * flash_amount;
	tex.rgb = mix(tex.rgb, flash_color.rgb, mask);
	COLOR = tex;
}
"""
	_hit_flash_material = ShaderMaterial.new()
	_hit_flash_material.shader = shader
	animated_sprite.material = _hit_flash_material

func _flash_sprite(color: Color, intensity: float, duration: float) -> void:
	if not animated_sprite:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	if _hit_flash_material:
		_hit_flash_material.set_shader_parameter("flash_color", color)
		_hit_flash_material.set_shader_parameter("flash_amount", intensity)
		_flash_tween = create_tween()
		_flash_tween.tween_interval(duration * 0.3)
		_flash_tween.tween_method(
			func(val: float) -> void: _hit_flash_material.set_shader_parameter("flash_amount", val),
			intensity,
			0.0,
			duration * 0.7
		)
	else:
		animated_sprite.modulate = color
		_flash_tween = create_tween()
		_flash_tween.tween_property(animated_sprite, "modulate", Color.WHITE, duration)

func _update_health_bar() -> void:
	var max_hp := maxi(max_health, 1)
	var ratio := clampf(float(_health) / float(max_hp), 0.0, 1.0)
	if health_fill:
		health_fill.size.x = _health_bar_width * ratio
		if ratio > 0.5:
			health_fill.color = Color(0.2, 0.95, 0.35, 1.0)
		elif ratio > 0.25:
			health_fill.color = Color(1.0, 0.8, 0.15, 1.0)
		else:
			health_fill.color = Color(1.0, 0.25, 0.25, 1.0)
	if health_label:
		health_label.text = "%d / %d" % [_health, max_hp]

func _die() -> void:
	_is_dead = true
	velocity = Vector2.ZERO
	died.emit()
	if is_inside_tree() and get_tree().current_scene:
		var timer := get_tree().create_timer(0.35)
		timer.timeout.connect(_reload_after_death)

func _reload_after_death() -> void:
	if is_inside_tree() and get_tree().current_scene:
		get_tree().reload_current_scene()
