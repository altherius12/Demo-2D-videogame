extends CanvasLayer

signal swap_weapon_requested
signal select_weapon_requested(weapon_index: int)

@export var show_on_desktop: bool = true
@export var stick_radius: float = 76.0
@export var knob_radius: float = 28.0
@export var deadzone: float = 0.15
@export var aim_shoot_threshold: float = 0.25

var move_vector: Vector2 = Vector2.ZERO
var aim_direction: Vector2 = Vector2.ZERO
var wants_shoot: bool = false
var is_touch_moving: bool = false
var is_touch_aiming: bool = false

var _move_finger: int = -1
var _aim_finger: int = -1
var _move_knob: Vector2 = Vector2.ZERO
var _aim_knob: Vector2 = Vector2.ZERO

@onready var move_pad: Control = $MovePad
@onready var aim_pad: Control = $AimPad
@onready var revolver_button: BaseButton = _find_weapon_button("Revolver")
@onready var submachine_button: BaseButton = _find_weapon_button("Submachine")
@onready var shotgun_button: BaseButton = _find_weapon_button("Shotgun")
@onready var swap_button: Button = get_node_or_null("SwapWeaponBtn") as Button

var _weapon_buttons: Array[Dictionary] = []
var _active_weapon_name: String = ""

func _find_weapon_button(btn_name: String) -> BaseButton:
	for path in ["WeaponBar/" + btn_name, btn_name]:
		var found := get_node_or_null(path) as BaseButton
		if found:
			return found
	return find_child(btn_name, true, false) as BaseButton

func _ready() -> void:
	var is_mobile := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	visible = show_on_desktop or is_mobile
	if move_pad:
		move_pad.draw.connect(_on_draw_move_pad)
	if aim_pad:
		aim_pad.draw.connect(_on_draw_aim_pad)

	_weapon_buttons = [
		{"btn": revolver_button, "index": 0, "name": "REVOLVER"},
		{"btn": submachine_button, "index": 1, "name": "SUBMACHINE"},
		{"btn": shotgun_button, "index": 2, "name": "SHOTGUN"},
	]
	for entry in _weapon_buttons:
		var btn := entry["btn"] as BaseButton
		var idx: int = entry["index"]
		if btn:
			btn.pressed.connect(func() -> void: select_weapon_requested.emit(idx))

	if swap_button:
		swap_button.pressed.connect(func() -> void: swap_weapon_requested.emit())
	_sync_weapon_button_pivots.call_deferred()
	_queue_redraw()

func _sync_weapon_button_pivots() -> void:
	for entry in _weapon_buttons:
		var btn := entry["btn"] as BaseButton
		if btn:
			btn.pivot_offset = btn.size * 0.5

func set_weapon_label(weapon_name: String) -> void:
	var upper_name := weapon_name.to_upper()
	var changed := (upper_name != _active_weapon_name)
	_active_weapon_name = upper_name
	var active_mod := Color(1.18, 1.18, 1.18, 1.0)
	var inactive_mod := Color(0.55, 0.55, 0.62, 0.78)
	for entry in _weapon_buttons:
		var btn := entry["btn"] as BaseButton
		if not btn:
			continue
		var is_active: bool = (upper_name == entry["name"])
		btn.pivot_offset = btn.size * 0.5
		var target_mod := active_mod if is_active else inactive_mod
		var target_scale := Vector2(1.12, 1.12) if is_active else Vector2(0.94, 0.94)
		btn.z_index = 2 if is_active else 0
		if changed and is_inside_tree():
			if btn.has_meta("select_tween"):
				var prev_t := btn.get_meta("select_tween") as Tween
				if prev_t and prev_t.is_valid():
					prev_t.kill()
			var t := btn.create_tween().set_parallel(true)
			t.tween_property(btn, "modulate", target_mod, 0.14)
			t.tween_property(btn, "scale", target_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			btn.set_meta("select_tween", t)
		else:
			btn.modulate = target_mod
			btn.scale = target_scale
	if swap_button:
		swap_button.text = "ARMA: %s" % upper_name

func is_touch_active() -> bool:
	return _move_finger != -1 or _aim_finger != -1

func is_pointer_over_weapon_buttons() -> bool:
	if not visible:
		return false
	var vp := get_viewport()
	if not vp:
		return false
	var mouse_pos := vp.get_mouse_position()
	for entry in _weapon_buttons:
		var btn := entry["btn"] as BaseButton
		if btn and btn.visible and btn.get_global_rect().has_point(mouse_pos):
			return true
	if swap_button and swap_button.visible and swap_button.get_global_rect().has_point(mouse_pos):
		return true
	return false

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)

func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	if ev.pressed:
		for entry in _weapon_buttons:
			var btn := entry["btn"] as BaseButton
			if btn and btn.get_global_rect().has_point(ev.position):
				select_weapon_requested.emit(int(entry["index"]))
				get_viewport().set_input_as_handled()
				return

		if swap_button and swap_button.get_global_rect().has_point(ev.position):
			swap_weapon_requested.emit()
			get_viewport().set_input_as_handled()
			return

		if move_pad and _move_finger == -1 and _is_in_stick_zone(move_pad, ev.position):
			_move_finger = ev.index
			_update_move_stick(ev.position)
			get_viewport().set_input_as_handled()
			return

		if aim_pad and _aim_finger == -1 and _is_in_stick_zone(aim_pad, ev.position):
			_aim_finger = ev.index
			_update_aim_stick(ev.position)
			get_viewport().set_input_as_handled()
			return
	else:
		if ev.index == _move_finger:
			_move_finger = -1
			_move_knob = Vector2.ZERO
			move_vector = Vector2.ZERO
			is_touch_moving = false
			_queue_redraw()
			get_viewport().set_input_as_handled()
		elif ev.index == _aim_finger:
			_aim_finger = -1
			_aim_knob = Vector2.ZERO
			wants_shoot = false
			is_touch_aiming = false
			_queue_redraw()
			get_viewport().set_input_as_handled()

func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	if ev.index == _move_finger:
		_update_move_stick(ev.position)
		get_viewport().set_input_as_handled()
	elif ev.index == _aim_finger:
		_update_aim_stick(ev.position)
		get_viewport().set_input_as_handled()

func _is_in_stick_zone(pad: Control, screen_pos: Vector2) -> bool:
	var center := pad.get_global_rect().get_center()
	return center.distance_to(screen_pos) <= stick_radius * 1.8

func _update_move_stick(screen_pos: Vector2) -> void:
	var center := move_pad.get_global_rect().get_center()
	var offset := screen_pos - center
	var clamped := offset.limit_length(stick_radius)
	_move_knob = clamped
	var normalized := clamped / stick_radius
	if normalized.length() < deadzone:
		move_vector = Vector2.ZERO
		is_touch_moving = false
	else:
		move_vector = normalized
		is_touch_moving = true
	_queue_redraw()

func _update_aim_stick(screen_pos: Vector2) -> void:
	var center := aim_pad.get_global_rect().get_center()
	var offset := screen_pos - center
	var clamped := offset.limit_length(stick_radius)
	_aim_knob = clamped
	var normalized := clamped / stick_radius
	if normalized.length() >= deadzone:
		aim_direction = normalized.normalized()
	is_touch_aiming = true
	wants_shoot = normalized.length() >= aim_shoot_threshold
	_queue_redraw()

func _queue_redraw() -> void:
	if move_pad:
		move_pad.queue_redraw()
	if aim_pad:
		aim_pad.queue_redraw()

func _on_draw_move_pad() -> void:
	_draw_stick(move_pad, _move_knob, Color(0.1, 0.96, 1.0, 0.85))

func _on_draw_aim_pad() -> void:
	_draw_stick(aim_pad, _aim_knob, Color(1.0, 0.1, 0.94, 0.85))

func _draw_stick(pad: Control, knob: Vector2, accent: Color) -> void:
	var center := pad.size * 0.5
	pad.draw_circle(center, stick_radius, Color(0.05, 0.06, 0.1, 0.45))
	pad.draw_arc(center, stick_radius, 0.0, TAU, 32, accent, 2.5)
	pad.draw_circle(center + knob, knob_radius, Color(accent.r, accent.g, accent.b, 0.75))
	pad.draw_arc(center + knob, knob_radius, 0.0, TAU, 24, Color.WHITE, 1.5)
