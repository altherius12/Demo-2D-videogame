extends CanvasLayer

signal sensitivity_changed(value: float)

const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
const LEVEL_SELECT_SCENE := "res://Scenes/level_select.tscn"
const CONTROLS_SETTINGS_PATH := "user://controls_settings.cfg"

const C_DIM := Color(0.88, 0.92, 0.98, 1.0)
const C_HOVER := Color(1.0, 0.9, 0.45, 1.0)
const C_CYAN := Color(0.1, 0.96, 1.0, 1.0)
const C_PAUSED_ACCENT := Color(1.0, 0.35, 0.45, 1.0)

const TEX_PANEL_CYAN := preload("res://UI/panel_frame_cyan.png")
const TEX_FRAME_CYAN := preload("res://UI/btn_frame_cyan_sm.png")
const TEX_FRAME_PURPLE := preload("res://UI/btn_frame_purple_sm.png")
const TEX_FRAME_ORANGE := preload("res://UI/btn_frame_orange_sm.png")
const TEX_FRAME_RED := preload("res://UI/btn_frame_red_sm.png")

@onready var _overlay: Control = $Overlay
@onready var _panel: PanelContainer = $Overlay/Center/Panel
@onready var _btn_resume: Button = $Overlay/Center/Panel/Margin/VBox/BtnResume
@onready var _btn_restart: Button = $Overlay/Center/Panel/Margin/VBox/BtnRestart
@onready var _btn_music: Button = $Overlay/Center/Panel/Margin/VBox/BtnMusic
@onready var _sens_box: PanelContainer = $Overlay/Center/Panel/Margin/VBox/SensitivityBox
@onready var _sens_label: Label = $Overlay/Center/Panel/Margin/VBox/SensitivityBox/HBox/SensLabel
@onready var _sens_slider: HSlider = $Overlay/Center/Panel/Margin/VBox/SensitivityBox/HBox/SensSlider
@onready var _sens_value: Label = $Overlay/Center/Panel/Margin/VBox/SensitivityBox/HBox/SensValue
@onready var _btn_levels: Button = $Overlay/Center/Panel/Margin/VBox/BtnLevels
@onready var _btn_main_menu: Button = $Overlay/Center/Panel/Margin/VBox/BtnMainMenu
@onready var _hud_pause_btn: Button = $HudPauseBtn

var _focus_items: Array[Control] = []
var _sens_normal_style: StyleBox
var _sens_active_style: StyleBox

static func load_saved_sensitivity() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(CONTROLS_SETTINGS_PATH) == OK:
		return clampf(float(cfg.get_value("controls", "aim_sensitivity", 1.0)), 0.2, 2.0)
	return 1.0

static func save_sensitivity(value: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONTROLS_SETTINGS_PATH)
	cfg.set_value("controls", "aim_sensitivity", clampf(value, 0.2, 2.0))
	cfg.save(CONTROLS_SETTINGS_PATH)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	_focus_items = [_btn_resume, _btn_restart, _btn_music, _sens_slider, _btn_levels, _btn_main_menu]
	_setup_panel_style()
	_setup_buttons()
	_setup_sensitivity_slot()
	_refresh_music_button()

	if _hud_pause_btn:
		_hud_pause_btn.focus_mode = Control.FOCUS_NONE
		var hud_norm := StyleBoxFlat.new()
		hud_norm.bg_color = Color(0.05, 0.07, 0.14, 0.92)
		hud_norm.border_color = C_CYAN
		hud_norm.set_border_width_all(2)
		hud_norm.set_corner_radius_all(5)
		var hud_hov := StyleBoxFlat.new()
		hud_hov.bg_color = Color(0.1, 0.12, 0.22, 0.98)
		hud_hov.border_color = C_HOVER
		hud_hov.set_border_width_all(2)
		hud_hov.set_corner_radius_all(5)
		_hud_pause_btn.add_theme_stylebox_override("normal", hud_norm)
		_hud_pause_btn.add_theme_stylebox_override("hover", hud_hov)
		_hud_pause_btn.add_theme_stylebox_override("pressed", hud_hov)
		_hud_pause_btn.add_theme_color_override("font_color", Color.WHITE)
		_hud_pause_btn.add_theme_color_override("font_hover_color", C_HOVER)
		_hud_pause_btn.add_theme_color_override("font_outline_color", Color.BLACK)
		_hud_pause_btn.add_theme_constant_override("outline_size", 4)
		_hud_pause_btn.pressed.connect(open_pause)

func _exit_tree() -> void:
	if get_tree() and get_tree().paused:
		get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	var toggle_pressed: bool = event.is_action_pressed("pause_menu") \
		or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)

	if toggle_pressed:
		if _overlay.visible:
			resume_game()
		else:
			open_pause()
		get_viewport().set_input_as_handled()
		return

	if not _overlay.visible:
		return

	if event.is_action_pressed("ui_cancel"):
		resume_game()
		get_viewport().set_input_as_handled()
		return

	if get_viewport().gui_get_focus_owner() == null and (
		event.is_action_pressed("ui_up")
		or event.is_action_pressed("ui_down")
		or event.is_action_pressed("ui_accept")
	):
		_btn_resume.grab_focus()
		get_viewport().set_input_as_handled()

func open_pause() -> void:
	if _overlay.visible or not is_inside_tree():
		return
	var owner_node := get_parent()
	if owner_node and owner_node.get("_is_dead"):
		return

	get_tree().paused = true
	_refresh_music_button()
	_overlay.visible = true
	if _hud_pause_btn:
		_hud_pause_btn.visible = false

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_btn_resume.grab_focus.call_deferred()

func resume_game() -> void:
	if not _overlay.visible:
		return
	_overlay.visible = false
	if _hud_pause_btn:
		_hud_pause_btn.visible = true
	if get_tree():
		get_tree().paused = false

	if DisplayServer.get_name() != "headless" and not DisplayServer.is_touchscreen_available():
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

func _on_restart() -> void:
	_overlay.visible = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_toggle_music() -> void:
	MusicManager.toggle_music_paused()
	_refresh_music_button()

func _on_level_select() -> void:
	_leave_to_scene(LEVEL_SELECT_SCENE, false)

func _on_main_menu() -> void:
	_leave_to_scene(MAIN_MENU_SCENE, true)

func _leave_to_scene(scene_path: String, stop_music: bool) -> void:
	_overlay.visible = false
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if stop_music:
		MusicManager.stop_music()
	get_tree().change_scene_to_file(scene_path)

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

func _setup_panel_style() -> void:
	if not _panel:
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
	_panel.add_theme_stylebox_override("panel", box)

func _setup_buttons() -> void:
	_btn_resume.pressed.connect(resume_game)
	_btn_restart.pressed.connect(_on_restart)
	_btn_music.pressed.connect(_on_toggle_music)
	_btn_levels.pressed.connect(_on_level_select)
	_btn_main_menu.pressed.connect(_on_main_menu)

	for i in range(_focus_items.size()):
		var ctrl := _focus_items[i]
		ctrl.focus_mode = Control.FOCUS_ALL
		if ctrl is Button:
			_style_menu_button(ctrl as Button)
			ctrl.mouse_entered.connect(func() -> void:
				if not ctrl.has_focus():
					ctrl.grab_focus()
			)
		var prev_ctrl := _focus_items[(i - 1 + _focus_items.size()) % _focus_items.size()]
		var next_ctrl := _focus_items[(i + 1) % _focus_items.size()]
		ctrl.focus_neighbor_top = ctrl.get_path_to(prev_ctrl)
		ctrl.focus_neighbor_bottom = ctrl.get_path_to(next_ctrl)

func _setup_sensitivity_slot() -> void:
	_sens_normal_style = _make_btn_style(TEX_FRAME_PURPLE, Color(0.75, 0.8, 0.92, 0.9), 16.0, 6.0)
	_sens_active_style = _make_btn_style(TEX_FRAME_ORANGE, Color.WHITE, 16.0, 6.0)
	if _sens_label:
		_sens_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_sens_label.add_theme_constant_override("outline_size", 5)
	if _sens_value:
		_sens_value.add_theme_color_override("font_outline_color", Color.BLACK)
		_sens_value.add_theme_constant_override("outline_size", 5)
	if _sens_box:
		_sens_box.add_theme_stylebox_override("panel", _sens_normal_style)
		_sens_box.mouse_entered.connect(func() -> void:
			if _sens_slider and not _sens_slider.has_focus():
				_sens_slider.grab_focus()
		)
	if not _sens_slider:
		return

	var initial := load_saved_sensitivity()
	_sens_slider.set_value_no_signal(initial)
	_update_sensitivity_label(initial)

	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color(0.14, 0.17, 0.28, 1.0)
	slider_bg.set_corner_radius_all(3)
	slider_bg.content_margin_top = 3
	slider_bg.content_margin_bottom = 3
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = C_CYAN
	slider_fill.set_corner_radius_all(3)
	_sens_slider.add_theme_stylebox_override("slider", slider_bg)
	_sens_slider.add_theme_stylebox_override("grabber_area", slider_fill)
	_sens_slider.add_theme_stylebox_override("grabber_area_highlight", slider_fill)

	_sens_slider.value_changed.connect(_on_sensitivity_changed)
	_sens_slider.focus_entered.connect(func() -> void:
		if _sens_box:
			_sens_box.add_theme_stylebox_override("panel", _sens_active_style)
		if _sens_label:
			_sens_label.add_theme_color_override("font_color", Color.WHITE)
	)
	_sens_slider.focus_exited.connect(func() -> void:
		if _sens_box:
			_sens_box.add_theme_stylebox_override("panel", _sens_normal_style)
		if _sens_label:
			_sens_label.add_theme_color_override("font_color", C_DIM)
	)
	_sens_slider.mouse_entered.connect(func() -> void:
		if not _sens_slider.has_focus():
			_sens_slider.grab_focus()
	)

func _on_sensitivity_changed(value: float) -> void:
	var clamped := clampf(value, 0.2, 2.0)
	_update_sensitivity_label(clamped)
	save_sensitivity(clamped)
	sensitivity_changed.emit(clamped)
	var owner_node := get_parent()
	if owner_node and owner_node.has_method("set_aim_sensitivity"):
		owner_node.call("set_aim_sensitivity", clamped)

func _update_sensitivity_label(value: float) -> void:
	if _sens_value:
		_sens_value.text = "%.1fx" % value

func _make_btn_style(tex: Texture2D, mod_col: Color = Color.WHITE, pad_x: float = 18.0, pad_y: float = 8.0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = tex
	style.modulate_color = mod_col
	style.texture_margin_left = 18.0
	style.texture_margin_top = 11.0
	style.texture_margin_right = 18.0
	style.texture_margin_bottom = 11.0
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style

func _style_menu_button(btn: Button) -> void:
	var normal_tex := TEX_FRAME_CYAN if btn == _btn_resume else (TEX_FRAME_RED if btn == _btn_main_menu else TEX_FRAME_PURPLE)
	var active_tex := TEX_FRAME_RED if btn == _btn_main_menu else TEX_FRAME_ORANGE
	var normal := _make_btn_style(normal_tex, Color(0.75, 0.8, 0.92, 0.9), 18.0, 8.0)
	var active := _make_btn_style(active_tex, Color.WHITE, 18.0, 8.0)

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
