extends Control

const GAME_SCENE := "res://Scenes/level_select.tscn"

const C_DIM           := Color(0.88, 0.92, 0.98, 1.0)
const C_HOVER         := Color(1.0, 0.9, 0.45, 1.0)
const C_CYAN          := Color(0.1, 0.96, 1.0, 1.0)
const C_PAUSED_ACCENT := Color(1.0, 0.35, 0.45, 1.0)

const TEX_BANNER_OPTIONS := preload("res://UI/btn_options.png")
const TEX_BANNER_CREDITS := preload("res://UI/btn_credits.png")
const TEX_PANEL_CYAN     := preload("res://UI/panel_frame_cyan.png")
const TEX_FRAME_CYAN     := preload("res://UI/btn_frame_cyan_sm.png")
const TEX_FRAME_PURPLE   := preload("res://UI/btn_frame_purple_sm.png")
const TEX_FRAME_ORANGE   := preload("res://UI/btn_frame_orange_sm.png")

@onready var _btn_play    : TextureButton  = _find_menu_button(["Play", "BtnPlay"])
@onready var _btn_options : TextureButton  = _find_menu_button(["Options", "BtnOptions"])
@onready var _btn_credits : TextureButton  = _find_menu_button(["Credits", "BtnCredits"])
@onready var _btn_exit    : TextureButton  = _find_menu_button(["Exit", "BtnExit"])
@onready var _overlay     : Control        = $Overlay
@onready var _ov_center   : Control        = get_node_or_null("Overlay/Center") as Control
@onready var _title_logo  : TextureRect    = _find_title_logo()
@onready var _ov_panel    : PanelContainer = $Overlay/Center/Panel
@onready var _ov_banner   : TextureRect    = $Overlay/Center/Panel/Margin/Box/OvBanner
@onready var _ov_body     : RichTextLabel  = $Overlay/Center/Panel/Margin/Box/OvBody
@onready var _btn_music   : Button         = $Overlay/Center/Panel/Margin/Box/BtnMusicToggle
@onready var _btn_close   : Button         = $Overlay/Center/Panel/Margin/Box/BtnClose
@onready var _flash       : ColorRect      = $Flash

var _buttons : Array[BaseButton] = []
var _last_menu_btn : BaseButton = null
var _logo_float_tween : Tween = null
var _is_transitioning : bool = false

func _find_menu_button(btn_names: Array[String]) -> TextureButton:
	for btn_name in btn_names:
		for path in ["Menu/" + btn_name, "VBox/" + btn_name]:
			var found := get_node_or_null(path) as TextureButton
			if found:
				return found
		var child := find_child(btn_name, true, false) as TextureButton
		if child:
			return child
	return null

func _find_title_logo() -> TextureRect:
	for node_name in ["Aletron", "TitleLogo"]:
		var found := get_node_or_null(node_name) as TextureRect
		if found:
			return found
	return null

func _ready() -> void:
	_overlay.visible     = false
	_flash.color         = Color(0, 0, 0, 0)
	_flash.mouse_filter  = Control.MOUSE_FILTER_IGNORE

	_buttons = []
	for candidate in [_btn_play, _btn_options, _btn_credits, _btn_exit]:
		if candidate:
			_buttons.append(candidate)

	var shine_shader := _create_btn_shine_shader()
	for i in range(_buttons.size()):
		var btn := _buttons[i]
		btn.focus_mode = Control.FOCUS_ALL
		btn.modulate = Color(0.88, 0.88, 0.88, 1.0)
		var mat := ShaderMaterial.new()
		mat.shader = shine_shader
		btn.material = mat
		btn.mouse_entered.connect(_on_btn_mouse_entered.bind(btn))
		btn.mouse_exited.connect(_on_btn_mouse_exited.bind(btn))
		btn.focus_entered.connect(_on_hover.bind(btn))
		btn.focus_exited.connect(_on_unhover.bind(btn))
		var prev_btn := _buttons[(i - 1 + _buttons.size()) % _buttons.size()]
		var next_btn := _buttons[(i + 1) % _buttons.size()]
		btn.focus_neighbor_top = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)

	if _btn_play:
		_btn_play.pressed.connect(_on_play)
	if _btn_options:
		_btn_options.pressed.connect(_on_options)
	if _btn_credits:
		_btn_credits.pressed.connect(_on_credits)
	if _btn_exit:
		_btn_exit.pressed.connect(_on_exit)
	_btn_close.pressed.connect(_close_overlay)
	_setup_overlay_panel_style()
	if _btn_music:
		_style_overlay_btn(_btn_music, TEX_FRAME_PURPLE, TEX_FRAME_ORANGE)
		_btn_music.pressed.connect(_on_toggle_music)
		_btn_music.mouse_entered.connect(func() -> void:
			if not _btn_music.has_focus():
				_btn_music.grab_focus()
		)
		_refresh_music_button()
	_style_overlay_btn(_btn_close, TEX_FRAME_CYAN, TEX_FRAME_ORANGE)
	_btn_close.mouse_entered.connect(func() -> void:
		if not _btn_close.has_focus():
			_btn_close.grab_focus()
	)
	if _btn_music:
		_btn_music.focus_neighbor_bottom = _btn_music.get_path_to(_btn_close)
		_btn_close.focus_neighbor_top = _btn_close.get_path_to(_btn_music)
	if _btn_play:
		_btn_play.grab_focus.call_deferred()
	_start_logo_float.call_deferred()

	# Fade-in: el FlashRect negro se hace transparente
	_flash.color = Color(0, 0, 0, 1)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)

func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return
	if _overlay.visible and event.is_action_pressed("ui_cancel"):
		_close_overlay()
		get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() == null and (
		event.is_action_pressed("ui_up")
		or event.is_action_pressed("ui_down")
		or event.is_action_pressed("ui_accept")
	):
		_focus_active_panel()

func _on_btn_mouse_entered(btn: BaseButton) -> void:
	if not btn.has_focus():
		btn.grab_focus()
	else:
		_on_hover(btn)

func _on_btn_mouse_exited(btn: BaseButton) -> void:
	if btn.has_focus():
		btn.release_focus()
	else:
		_on_unhover(btn)

func _focus_active_panel() -> void:
	if _overlay.visible:
		if _btn_music and _btn_music.visible:
			_btn_music.grab_focus()
		else:
			_btn_close.grab_focus()
	elif not _buttons.is_empty():
		_buttons[0].grab_focus()

func _start_logo_float() -> void:
	if not _title_logo:
		return
	var base_y := _title_logo.position.y
	_logo_float_tween = create_tween().set_loops()
	_logo_float_tween.tween_property(_title_logo, "position:y", base_y - 12.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_logo_float_tween.tween_property(_title_logo, "position:y", base_y + 12.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# ── Hover: brillo neón + zoom suave al pasar el cursor ────────────────────────
func _on_hover(btn: BaseButton) -> void:
	btn.pivot_offset = btn.size * 0.5
	var t := btn.create_tween().set_parallel(true)
	t.tween_property(btn, "modulate", Color(1.15, 1.15, 1.15, 1.0), 0.12)
	t.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_trigger_btn_shine(btn)

func _create_btn_shine_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float shine_progress = -1.0;
uniform float shine_width = 0.16;
uniform float shine_strength = 0.65;
uniform vec3 shine_color = vec3(0.85, 0.98, 1.0);

void fragment() {
	if (shine_progress >= 0.0 && shine_progress <= 1.0) {
		float pos = mix(-0.35, 1.55, shine_progress);
		float diag = UV.x + UV.y * 0.32;
		float band = smoothstep(shine_width, 0.0, abs(diag - pos));
		COLOR.rgb += shine_color * band * shine_strength * COLOR.a;
	}
}
"""
	return sh

func _trigger_btn_shine(btn: BaseButton) -> void:
	var mat := btn.material as ShaderMaterial
	if not mat:
		return
	if btn.has_meta("shine_tween"):
		var old_t := btn.get_meta("shine_tween") as Tween
		if old_t and old_t.is_valid():
			old_t.kill()
	mat.set_shader_parameter("shine_progress", 0.0)
	var st := btn.create_tween()
	st.tween_method(func(v: float) -> void: mat.set_shader_parameter("shine_progress", v), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	st.tween_callback(func() -> void: mat.set_shader_parameter("shine_progress", -1.0))
	btn.set_meta("shine_tween", st)

func _on_unhover(btn: BaseButton) -> void:
	btn.pivot_offset = btn.size * 0.5
	var t := btn.create_tween().set_parallel(true)
	t.tween_property(btn, "modulate", Color(0.88, 0.88, 0.88, 1.0), 0.18)
	t.tween_property(btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ── Acciones ──────────────────────────────────────────────────────────────────
func _on_play() -> void:
	if _is_transitioning:
		return
	_lock()
	if not _title_logo:
		_do_fade(func(): get_tree().change_scene_to_file(GAME_SCENE))
		return

	if _logo_float_tween and _logo_float_tween.is_valid():
		_logo_float_tween.kill()

	# Colocar el logo por encima de los botones del menú para cubrir la pantalla
	move_child(_title_logo, _flash.get_index())
	_title_logo.pivot_offset = _title_logo.size * 0.5
	var center_pos := get_viewport_rect().size * 0.5 - _title_logo.size * 0.5

	_flash.color = Color(0, 0, 0, 0)
	RenderingServer.set_default_clear_color(Color.BLACK)

	var t := create_tween().set_parallel(true)
	t.tween_property(_title_logo, "position", center_pos, 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.tween_property(_title_logo, "scale", Vector2(16.0, 16.0), 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.tween_property(_flash, "color:a", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))

func _on_options() -> void:
	_last_menu_btn = _btn_options
	if _ov_banner:
		_ov_banner.texture = TEX_BANNER_OPTIONS
	_ov_body.text = (
		"[table=2]"
		+ "[cell][color=#19f5ff][b]MOVE[/b][/color]      [/cell][cell]WASD / LEFT STICK[/cell]"
		+ "[cell][color=#19f5ff][b]AIM[/b][/color]      [/cell][cell]MOUSE / RIGHT STICK[/cell]"
		+ "[cell][color=#19f5ff][b]SHOOT[/b][/color]      [/cell][cell]CLICK / SPACE / R1 / RT[/cell]"
		+ "[cell][color=#19f5ff][b]WEAPONS[/b][/color]      [/cell][cell]1 2 3 / Y / L1[/cell]"
		+ "[cell][color=#19f5ff][b]PAUSE[/b][/color]      [/cell][cell]ESC / START[/cell]"
		+ "[/table]"
	)
	if _btn_music:
		_btn_music.visible = true
	_refresh_music_button()
	_show_overlay()

func _on_credits() -> void:
	_last_menu_btn = _btn_credits
	if _ov_banner:
		_ov_banner.texture = TEX_BANNER_CREDITS
	_ov_body.text = (
		"[table=2]"
		+ "[cell][color=#19f5ff][b]DESIGN & CODE[/b][/color]    [/cell][cell]DABS[/cell]"
		+ "[cell][color=#19f5ff][b]ENGINE[/b][/color]    [/cell][cell]GODOT 4.6[/cell]"
		+ "[/table]\n\n[color=#ffe673]THANKS FOR PLAYING![/color]"
	)
	if _btn_music:
		_btn_music.visible = false
	_show_overlay()

func _on_toggle_music() -> void:
	MusicManager.toggle_music_paused()
	_refresh_music_button()

func _refresh_music_button() -> void:
	if not _btn_music:
		return
	var paused: bool = MusicManager.is_paused
	_btn_music.text = "MUSIC: PAUSED" if paused else "MUSIC: PLAYING"
	var accent := C_PAUSED_ACCENT if paused else C_CYAN
	_btn_music.add_theme_color_override("font_color", accent)
	_btn_music.add_theme_color_override("font_hover_color", Color.WHITE)
	_btn_music.add_theme_color_override("font_focus_color", Color.WHITE)
	_btn_music.add_theme_color_override("font_pressed_color", accent)

func _on_exit() -> void:
	if _is_transitioning:
		return
	_lock()
	MusicManager.stop_music()
	_do_fade(func(): get_tree().quit())

# ── Overlay ───────────────────────────────────────────────────────────────────
func _show_overlay() -> void:
	for btn in _buttons:
		btn.focus_mode = Control.FOCUS_NONE
	if _ov_center:
		_ov_center.visible = true
	if _ov_banner:
		_ov_banner.visible = true
	_overlay.modulate.a = 0.0
	_overlay.visible    = true
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.18)
	if _btn_music and _btn_music.visible:
		_btn_music.grab_focus()
	else:
		_btn_close.grab_focus()

func _close_overlay() -> void:
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 0.0, 0.14)
	t.tween_callback(func():
		_overlay.visible = false
		for btn in _buttons:
			btn.focus_mode = Control.FOCUS_ALL
		if _last_menu_btn and is_instance_valid(_last_menu_btn):
			_last_menu_btn.grab_focus()
		elif not _buttons.is_empty():
			_buttons[0].grab_focus()
	)

# ── Transición de salida: FlashRect negro se opaca y luego cambia escena ──────
func _do_fade(callback: Callable) -> void:
	_flash.color = Color(0, 0, 0, 0)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 1.0, 0.3).set_ease(Tween.EASE_IN)
	t.tween_callback(callback)

func _lock() -> void:
	_is_transitioning = true
	for btn in _buttons:
		btn.disabled = true

# ── Estilo con marcos del Atlas (igual que el menú de pausa) ─────────────────
func _setup_overlay_panel_style() -> void:
	if not _ov_panel:
		return
	var box := StyleBoxTexture.new()
	box.texture = TEX_PANEL_CYAN
	box.modulate_color = Color(0.85, 0.92, 1.0, 0.96)
	box.texture_margin_left = 36.0
	box.texture_margin_top = 24.0
	box.texture_margin_right = 36.0
	box.texture_margin_bottom = 24.0
	box.content_margin_left = 18.0
	box.content_margin_right = 18.0
	box.content_margin_top = 14.0
	box.content_margin_bottom = 14.0
	_ov_panel.add_theme_stylebox_override("panel", box)

func _make_btn_style(tex: Texture2D, mod_col: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = tex
	style.modulate_color = mod_col
	style.texture_margin_left = 18.0
	style.texture_margin_top = 11.0
	style.texture_margin_right = 18.0
	style.texture_margin_bottom = 11.0
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

func _style_overlay_btn(btn: Button, normal_tex: Texture2D, active_tex: Texture2D) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	var normal := _make_btn_style(normal_tex, Color(0.75, 0.8, 0.92, 0.9))
	var active := _make_btn_style(active_tex, Color.WHITE)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", active)
	btn.add_theme_stylebox_override("focus", active)
	btn.add_theme_stylebox_override("pressed", active)
	btn.add_theme_color_override("font_color", C_DIM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", C_HOVER)
	btn.add_theme_color_override("font_outline_color", Color.BLACK)
	btn.add_theme_constant_override("outline_size", 5)

	btn.focus_entered.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var t := btn.create_tween()
		t.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	btn.focus_exited.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var t := btn.create_tween()
		t.tween_property(btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
