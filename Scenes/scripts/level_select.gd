@tool
extends Control

const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
const CARD_SIZE := Vector2(180, 240)
const CARD_FRAME_TEXTURES: Array[Texture2D] = [
	preload("res://UI/card_frame_green.png"),
	preload("res://UI/card_frame_red.png"),
	preload("res://UI/card_frame_purple.png"),
	preload("res://UI/card_frame_orange.png"),
]

@onready var _banner: TextureRect = $Banner
@onready var _cards_row: HBoxContainer = $Center/CardsRow
@onready var _btn_back: TextureButton = $BtnBack
@onready var _flash: ColorRect = $Flash

var _interactive_buttons: Array[BaseButton] = []
var _unlocked_cards: Array[BaseButton] = []
var _is_transitioning: bool = false

func _ready() -> void:
	if Engine.is_editor_hint():
		_build_cards(true)
		return
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_back.focus_mode = Control.FOCUS_ALL
	_btn_back.modulate = Color(0.9, 0.9, 0.9, 1.0)
	_btn_back.mouse_entered.connect(_on_focusable_mouse_entered.bind(_btn_back))
	_btn_back.mouse_exited.connect(_on_focusable_mouse_exited.bind(_btn_back))
	_btn_back.focus_entered.connect(_on_card_hover.bind(_btn_back))
	_btn_back.focus_exited.connect(_on_card_unhover.bind(_btn_back))
	_btn_back.pressed.connect(_on_back)
	var back_mat := ShaderMaterial.new()
	back_mat.shader = _create_shine_shader()
	_btn_back.material = back_mat
	_interactive_buttons.append(_btn_back)

	_build_cards()
	_setup_controller_focus()

	_flash.color = Color(0, 0, 0, 1)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)
	_start_banner_float.call_deferred()

func _start_banner_float() -> void:
	if not _banner:
		return
	var base_y := _banner.position.y
	var float_tween := create_tween().set_loops()
	float_tween.tween_property(_banner, "position:y", base_y - 12.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tween.tween_property(_banner, "position:y", base_y + 12.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _is_transitioning:
		return
	if event.is_action_pressed("ui_cancel"):
		_on_back()
		return
	if get_viewport().gui_get_focus_owner() == null and (
		event.is_action_pressed("ui_left")
		or event.is_action_pressed("ui_right")
		or event.is_action_pressed("ui_up")
		or event.is_action_pressed("ui_down")
		or event.is_action_pressed("ui_accept")
	):
		if not _unlocked_cards.is_empty():
			_unlocked_cards[0].grab_focus()
		else:
			_btn_back.grab_focus()

func _build_cards(editor_preview: bool = false) -> void:
	for child in _cards_row.get_children():
		_cards_row.remove_child(child)
		child.queue_free()

	var unlocked_idx := LevelProgress.LEVELS.size() - 1 if editor_preview else LevelProgress.get_unlocked_index()
	var card_shine_shader := null if editor_preview else _create_shine_shader()

	for i in range(LevelProgress.LEVELS.size()):
		var info := LevelProgress.LEVELS[i]
		var unlocked := i <= unlocked_idx

		var card := Button.new()
		card.custom_minimum_size = CARD_SIZE
		card.text = ""
		card.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
		_clear_button_boxes(card)

		var preview_path: String = info.get("preview", "")
		if not preview_path.is_empty() and ResourceLoader.exists(preview_path):
			var preview := TextureRect.new()
			preview.set_anchors_preset(Control.PRESET_FULL_RECT)
			preview.offset_left = 10.0
			preview.offset_top = 10.0
			preview.offset_right = -10.0
			preview.offset_bottom = -10.0
			preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
			preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			preview.texture = load(preview_path)
			preview.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.22, 0.22, 0.25, 0.45)
			preview.use_parent_material = not editor_preview
			card.add_child(preview)
		else:
			var fallback_bg := ColorRect.new()
			fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			fallback_bg.offset_left = 10.0
			fallback_bg.offset_top = 10.0
			fallback_bg.offset_right = -10.0
			fallback_bg.offset_bottom = -10.0
			fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fallback_bg.color = Color(0.05, 0.06, 0.09, 0.92) if unlocked else Color(0.02, 0.02, 0.03, 0.92)
			fallback_bg.use_parent_material = not editor_preview
			card.add_child(fallback_bg)

		var frame := NinePatchRect.new()
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.texture = CARD_FRAME_TEXTURES[i % CARD_FRAME_TEXTURES.size()]
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		frame.draw_center = false
		frame.patch_margin_left = 44
		frame.patch_margin_top = 34
		frame.patch_margin_right = 44
		frame.patch_margin_bottom = 34
		frame.modulate = Color(0.95, 0.98, 1.0, 1.0) if unlocked else Color(0.25, 0.28, 0.34, 0.75)
		frame.use_parent_material = not editor_preview
		card.add_child(frame)

		_add_card_labels(card, info, unlocked, editor_preview)

		if unlocked and not editor_preview:
			var card_mat := ShaderMaterial.new()
			card_mat.shader = card_shine_shader
			card.material = card_mat
			var path: String = info["path"]
			card.mouse_entered.connect(_on_focusable_mouse_entered.bind(card))
			card.mouse_exited.connect(_on_focusable_mouse_exited.bind(card))
			card.focus_entered.connect(_on_card_hover.bind(card))
			card.focus_exited.connect(_on_card_unhover.bind(card))
			card.pressed.connect(_on_level_selected.bind(card, path))
			_interactive_buttons.append(card)
			_unlocked_cards.append(card)
		elif not unlocked:
			card.disabled = true

		_cards_row.add_child(card)

func _add_card_labels(card: Button, info: Dictionary, unlocked: bool, editor_preview: bool) -> void:
	var plate := ColorRect.new()
	plate.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	plate.offset_left = 14.0
	plate.offset_top = -66.0
	plate.offset_right = -14.0
	plate.offset_bottom = -14.0
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.color = Color(0.03, 0.04, 0.09, 0.84)
	card.add_child(plate)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 4.0
	vbox.offset_top = 4.0
	vbox.offset_right = -4.0
	vbox.offset_bottom = -4.0
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 1)
	plate.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = str(info.get("title", "LEVEL")).to_upper()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color.WHITE if unlocked else Color(0.55, 0.58, 0.65, 0.8))
	title_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	title_lbl.add_theme_constant_override("outline_size", 5)
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = str(info.get("subtitle", "")).to_upper() if unlocked else "LOCKED"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", Color(0.1, 0.96, 1.0, 0.95) if unlocked else Color(1.0, 0.35, 0.45, 0.85))
	sub_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	sub_lbl.add_theme_constant_override("outline_size", 3)
	vbox.add_child(sub_lbl)

	if not editor_preview and unlocked and LevelProgress.is_level_completed(str(info.get("id", ""))):
		var cleared_lbl := Label.new()
		cleared_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
		cleared_lbl.offset_left = 14.0
		cleared_lbl.offset_top = 14.0
		cleared_lbl.offset_right = -14.0
		cleared_lbl.offset_bottom = 32.0
		cleared_lbl.text = "CLEARED"
		cleared_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cleared_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cleared_lbl.add_theme_font_size_override("font_size", 11)
		cleared_lbl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.55, 1.0))
		cleared_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		cleared_lbl.add_theme_constant_override("outline_size", 4)
		card.add_child(cleared_lbl)

func _setup_controller_focus() -> void:
	for i in range(_unlocked_cards.size()):
		var card := _unlocked_cards[i]
		if i > 0:
			card.focus_neighbor_left = card.get_path_to(_unlocked_cards[i - 1])
		if i + 1 < _unlocked_cards.size():
			card.focus_neighbor_right = card.get_path_to(_unlocked_cards[i + 1])
		card.focus_neighbor_bottom = card.get_path_to(_btn_back)
	if not _unlocked_cards.is_empty():
		_btn_back.focus_neighbor_top = _btn_back.get_path_to(_unlocked_cards[0])
		_unlocked_cards[0].grab_focus.call_deferred()
	else:
		_btn_back.grab_focus.call_deferred()

func _on_focusable_mouse_entered(btn: BaseButton) -> void:
	if not btn.has_focus():
		btn.grab_focus()
	else:
		_on_card_hover(btn)

func _on_focusable_mouse_exited(btn: BaseButton) -> void:
	if btn.has_focus():
		btn.release_focus()
	else:
		_on_card_unhover(btn)

func _clear_button_boxes(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.add_theme_stylebox_override("disabled", empty)

func _on_card_hover(card: BaseButton) -> void:
	card.pivot_offset = card.size * 0.5
	var t := card.create_tween().set_parallel(true)
	t.tween_property(card, "modulate", Color(1.18, 1.18, 1.18, 1.0), 0.12)
	t.tween_property(card, "scale", Vector2(1.06, 1.06), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_trigger_shine(card)

func _create_shine_shader() -> Shader:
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

func _trigger_shine(btn: BaseButton) -> void:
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

func _on_card_unhover(card: BaseButton) -> void:
	card.pivot_offset = card.size * 0.5
	var t := card.create_tween().set_parallel(true)
	t.tween_property(card, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)
	t.tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_level_selected(card: Button, scene_path: String) -> void:
	if _is_transitioning:
		return
	_lock()
	if not is_instance_valid(card):
		_do_fade(func(): get_tree().change_scene_to_file(scene_path))
		return

	var slot_idx := card.get_index()
	var placeholder := Control.new()
	placeholder.custom_minimum_size = card.size
	placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_row.add_child(placeholder)
	_cards_row.move_child(placeholder, slot_idx)

	card.reparent(self, true)
	move_child(card, _flash.get_index())
	card.pivot_offset = card.size * 0.5
	var center_pos := get_viewport_rect().size * 0.5 - card.size * 0.5

	_flash.color = Color(0, 0, 0, 0)
	RenderingServer.set_default_clear_color(Color.BLACK)

	var t := create_tween().set_parallel(true)
	t.tween_property(card, "position", center_pos, 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.tween_property(card, "scale", Vector2(10.0, 10.0), 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.tween_property(_flash, "color:a", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func(): get_tree().change_scene_to_file(scene_path))

func _on_back() -> void:
	if _is_transitioning:
		return
	_lock()
	_do_fade(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))

func _do_fade(callback: Callable) -> void:
	_flash.color = Color(0, 0, 0, 0)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 1.0, 0.25).set_ease(Tween.EASE_IN)
	t.tween_callback(callback)

func _lock() -> void:
	_is_transitioning = true
	for btn in _interactive_buttons:
		btn.disabled = true
