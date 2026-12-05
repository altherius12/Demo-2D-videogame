extends CanvasLayer

signal sensitivity_changed(value: float)

const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
const LEVEL_SELECT_SCENE := "res://Scenes/level_select.tscn"
const CONTROLS_SETTINGS_PATH := "user://controls_settings.cfg"

const C_DIM := Color(0.68, 0.72, 0.82, 1.0)
const C_HOVER := Color(0.967, 0.0, 0.449, 1.0)
const C_CYAN := Color(0.1, 0.96, 1.0, 1.0)
const C_PAUSED_ACCENT := Color(1.0, 0.35, 0.45, 1.0)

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
var _sens_normal_style: StyleBoxFlat
var _sens_active_style: StyleBoxFlat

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
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.04, 0.08, 0.94)
	box.border_color = Color(0.1, 0.96, 1.0, 0.75)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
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
	_sens_normal_style = _make_slot_style(Color(0.08, 0.09, 0.16, 0.75), Color(0.22, 0.26, 0.38, 0.7), 1)
	_sens_active_style = _make_slot_style(Color(0.15, 0.08, 0.18, 0.95), C_HOVER, 2)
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

func _make_slot_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(10)
	return style

func _style_menu_button(btn: Button) -> void:
	var normal := _make_slot_style(Color(0.08, 0.09, 0.16, 0.75), Color(0.22, 0.26, 0.38, 0.7), 1)
	var active := _make_slot_style(Color(0.15, 0.08, 0.18, 0.95), C_HOVER, 2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", active)
	btn.add_theme_stylebox_override("focus", active)
	btn.add_theme_stylebox_override("pressed", active)
	btn.add_theme_color_override("font_color", C_DIM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", C_HOVER)
