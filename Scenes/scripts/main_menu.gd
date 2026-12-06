extends Control

const GAME_SCENE := "res://Scenes/level_select.tscn"

# Blanco puro para texto normal, gris para inactivo
const C_WHITE  := Color(0.967, 0.0, 0.449, 1.0)
const C_DIM    := Color(0.599, 0.0, 0.511, 1.0)
const C_ACCENT := Color(1.0, 1.0, 1.0, 1.0)

@onready var _btn_play    : TextureButton = _find_menu_button("BtnPlay")
@onready var _btn_options : TextureButton = _find_menu_button("BtnOptions")
@onready var _btn_credits : TextureButton = _find_menu_button("BtnCredits")
@onready var _btn_exit    : TextureButton = _find_menu_button("BtnExit")
@onready var _overlay     : Control       = $Overlay
@onready var _ov_title    : Label         = $Overlay/Box/OvTitle
@onready var _ov_body     : RichTextLabel = $Overlay/Box/OvBody
@onready var _music_row   : Control       = $Overlay/Box/MusicRow
@onready var _btn_music   : Button        = $Overlay/Box/MusicRow/BtnMusicToggle
@onready var _btn_close   : Button        = $Overlay/Box/BtnClose
@onready var _flash       : ColorRect     = $Flash

var _buttons : Array[BaseButton] = []
var _last_menu_btn : BaseButton = null

func _find_menu_button(btn_name: String) -> TextureButton:
	for path in ["Menu/" + btn_name, "VBox/" + btn_name]:
		var found := get_node_or_null(path) as TextureButton
		if found:
			return found
	return find_child(btn_name, true, false) as TextureButton

func _ready() -> void:
	_overlay.visible     = false
	_flash.color         = Color(0, 0, 0, 0)
	_flash.mouse_filter  = Control.MOUSE_FILTER_IGNORE

	_buttons = [_btn_play, _btn_options, _btn_credits, _btn_exit]

	for i in range(_buttons.size()):
		var btn := _buttons[i]
		btn.focus_mode = Control.FOCUS_ALL
		btn.modulate = Color(0.88, 0.88, 0.88, 1.0)
		btn.mouse_entered.connect(_on_btn_mouse_entered.bind(btn))
		btn.mouse_exited.connect(_on_btn_mouse_exited.bind(btn))
		btn.focus_entered.connect(_on_hover.bind(btn))
		btn.focus_exited.connect(_on_unhover.bind(btn))
		var prev_btn := _buttons[(i - 1 + _buttons.size()) % _buttons.size()]
		var next_btn := _buttons[(i + 1) % _buttons.size()]
		btn.focus_neighbor_top = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)

	_btn_play.pressed.connect(_on_play)
	_btn_options.pressed.connect(_on_options)
	_btn_credits.pressed.connect(_on_credits)
	_btn_exit.pressed.connect(_on_exit)
	_btn_close.pressed.connect(_close_overlay)
	if _btn_music:
		_btn_music.focus_mode = Control.FOCUS_ALL
		_btn_music.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_btn_music.add_theme_color_override("font_focus_color", Color.WHITE)
		_btn_music.pressed.connect(_on_toggle_music)
		_btn_music.mouse_entered.connect(func() -> void:
			if not _btn_music.has_focus():
				_btn_music.grab_focus()
		)
		_refresh_music_button()
	_style_btn(_btn_close)
	_btn_close.mouse_entered.connect(func() -> void:
		if not _btn_close.has_focus():
			_btn_close.grab_focus()
	)
	if _btn_music:
		_btn_music.focus_neighbor_bottom = _btn_music.get_path_to(_btn_close)
		_btn_close.focus_neighbor_top = _btn_close.get_path_to(_btn_music)
	_btn_play.grab_focus.call_deferred()

	# Fade-in: el FlashRect negro se hace transparente
	_flash.color = Color(0, 0, 0, 1)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)

func _unhandled_input(event: InputEvent) -> void:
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
		if _music_row and _music_row.visible and _btn_music:
			_btn_music.grab_focus()
		else:
			_btn_close.grab_focus()
	elif not _buttons.is_empty():
		_buttons[0].grab_focus()

# ── Hover: brillo neón + zoom suave al pasar el cursor ────────────────────────
func _on_hover(btn: BaseButton) -> void:
	btn.pivot_offset = btn.size * 0.5
	var t := btn.create_tween().set_parallel(true)
	t.tween_property(btn, "modulate", Color(1.15, 1.15, 1.15, 1.0), 0.12)
	t.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_unhover(btn: BaseButton) -> void:
	btn.pivot_offset = btn.size * 0.5
	var t := btn.create_tween().set_parallel(true)
	t.tween_property(btn, "modulate", Color(0.88, 0.88, 0.88, 1.0), 0.18)
	t.tween_property(btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ── Acciones ──────────────────────────────────────────────────────────────────
func _on_play() -> void:
	_lock()
	_do_fade(func(): get_tree().change_scene_to_file(GAME_SCENE))

func _on_options() -> void:
	_last_menu_btn = _btn_options
	_ov_title.text = "options"
	_ov_body.text = (
		"[b]move[/b]            wasd  /  left stick\n"
		+ "[b]aim[/b]             mouse  /  right stick\n"
		+ "[b]shoot[/b]           click  /  space  /  r1 (rb)  /  rt\n"
		+ "[b]weapons[/b]         1 2 3  /  y  /  l1 (lb)\n"
		+ "[b]pause[/b]           esc  /  start (menu)"
	)
	if _music_row:
		_music_row.visible = true
	_refresh_music_button()
	_show_overlay()

func _on_credits() -> void:
	_last_menu_btn = _btn_credits
	_ov_title.text = "credits"
	_ov_body.text = (
		"design & code    dabs\n\n"
		+ "engine           godot 4.6\n\n"
		+ "thanks for playing."
	)
	if _music_row:
		_music_row.visible = false
	_show_overlay()

func _on_toggle_music() -> void:
	MusicManager.toggle_music_paused()
	_refresh_music_button()

func _refresh_music_button() -> void:
	if not _btn_music:
		return
	var paused: bool = MusicManager.is_paused
	_btn_music.text = "PAUSED  [resume]" if paused else "PLAYING  [pause]"
	var accent := Color(1.0, 0.35, 0.45, 1.0) if paused else Color(0.1, 0.96, 1.0, 1.0)
	_btn_music.add_theme_color_override("font_color", accent)
	_btn_music.add_theme_color_override("font_hover_color", Color.WHITE)
	_btn_music.add_theme_color_override("font_pressed_color", accent)

func _on_exit() -> void:
	_lock()
	MusicManager.stop_music()
	_do_fade(func(): get_tree().quit())

# ── Overlay ───────────────────────────────────────────────────────────────────
func _show_overlay() -> void:
	for btn in _buttons:
		btn.focus_mode = Control.FOCUS_NONE
	_overlay.modulate.a = 0.0
	_overlay.visible    = true
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.18)
	if _music_row and _music_row.visible and _btn_music:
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
	for btn in _buttons:
		btn.disabled = true

# ── Estilo minimalista de botones: sin fondo, sin borde, texto a la izquierda ─
func _style_btn(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal",   empty)
	btn.add_theme_stylebox_override("hover",    empty)
	btn.add_theme_stylebox_override("pressed",  empty)
	btn.add_theme_stylebox_override("focus",    empty)
	btn.add_theme_stylebox_override("disabled", empty)

	btn.add_theme_color_override("font_color",          C_DIM)
	btn.add_theme_color_override("font_hover_color",    C_WHITE)
	btn.add_theme_color_override("font_focus_color",    C_WHITE)
	btn.add_theme_color_override("font_pressed_color",  C_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.2, 0.2, 0.2, 1))
	btn.add_theme_font_size_override("font_size", 44)

	# Forzar alineación izquierda y quitar expansión horizontal automática
	btn.alignment         = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.modulate = C_DIM
