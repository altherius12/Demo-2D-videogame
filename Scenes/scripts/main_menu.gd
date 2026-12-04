extends Control

const GAME_SCENE := "res://Scenes/level_select.tscn"

# Blanco puro para texto normal, gris para inactivo
const C_WHITE  := Color(1.0, 1.0, 1.0, 1.0)
const C_DIM    := Color(0.35, 0.35, 0.35, 1.0)
const C_ACCENT := Color(1.0, 1.0, 1.0, 1.0)

@onready var _btn_play    : TextureButton = $VBox/BtnPlay
@onready var _btn_options : TextureButton = $VBox/BtnOptions
@onready var _btn_credits : TextureButton = $VBox/BtnCredits
@onready var _btn_exit    : TextureButton = $VBox/BtnExit
@onready var _overlay     : Control       = $Overlay
@onready var _ov_title    : Label         = $Overlay/Box/OvTitle
@onready var _ov_body     : RichTextLabel = $Overlay/Box/OvBody
@onready var _btn_close   : Button        = $Overlay/Box/BtnClose
@onready var _flash       : ColorRect     = $Flash

var _buttons : Array[BaseButton] = []

func _ready() -> void:
	_overlay.visible     = false
	_flash.color         = Color(0, 0, 0, 0)
	_flash.mouse_filter  = Control.MOUSE_FILTER_IGNORE

	_buttons = [_btn_play, _btn_options, _btn_credits, _btn_exit]

	for btn in _buttons:
		btn.modulate = Color(0.88, 0.88, 0.88, 1.0)
		btn.mouse_entered.connect(_on_hover.bind(btn))
		btn.mouse_exited.connect(_on_unhover.bind(btn))

	_btn_play.pressed.connect(_on_play)
	_btn_options.pressed.connect(_on_options)
	_btn_credits.pressed.connect(_on_credits)
	_btn_exit.pressed.connect(_on_exit)
	_btn_close.pressed.connect(_close_overlay)
	_style_btn(_btn_close)

	# Fade-in: el FlashRect negro se hace transparente
	_flash.color = Color(0, 0, 0, 1)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)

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
	_ov_title.text = "options"
	_ov_body.text = (
		"[b]move[/b]            wasd\n"
		+ "[b]aim[/b]             mouse\n"
		+ "[b]shoot[/b]           left click  /  space\n"
		+ "[b]weapon 1 / 2[/b]    keys 1  2\n"
		+ "[b]swap weapon[/b]     q\n"
		+ "[b]main menu[/b]       esc"
	)
	_show_overlay()

func _on_credits() -> void:
	_ov_title.text = "credits"
	_ov_body.text = (
		"design & code    dabs\n\n"
		+ "engine           godot 4.6\n\n"
		+ "thanks for playing."
	)
	_show_overlay()

func _on_exit() -> void:
	_lock()
	_do_fade(func(): get_tree().quit())

# ── Overlay ───────────────────────────────────────────────────────────────────
func _show_overlay() -> void:
	_overlay.modulate.a = 0.0
	_overlay.visible    = true
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.18)

func _close_overlay() -> void:
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 0.0, 0.14)
	t.tween_callback(func(): _overlay.visible = false)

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
	btn.add_theme_color_override("font_pressed_color",  C_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.2, 0.2, 0.2, 1))
	btn.add_theme_font_size_override("font_size", 44)

	# Forzar alineación izquierda y quitar expansión horizontal automática
	btn.alignment         = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.modulate = C_DIM
