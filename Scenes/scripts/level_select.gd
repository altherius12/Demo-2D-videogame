extends Control

const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
const CARD_SIZE := Vector2(180, 240)
const CARD_FRAME_TEXTURES: Array[Texture2D] = [
	preload("res://UI/card_frame_green.png"),
	preload("res://UI/card_frame_red.png"),
	preload("res://UI/card_frame_purple.png"),
	preload("res://UI/card_frame_orange.png"),
]

@onready var _cards_row: HBoxContainer = $Center/CardsRow
@onready var _btn_back: TextureButton = $BtnBack
@onready var _flash: ColorRect = $Flash

var _interactive_buttons: Array[BaseButton] = []
var _unlocked_cards: Array[BaseButton] = []

func _ready() -> void:
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_back.focus_mode = Control.FOCUS_ALL
	_btn_back.modulate = Color(0.9, 0.9, 0.9, 1.0)
	_btn_back.mouse_entered.connect(_on_focusable_mouse_entered.bind(_btn_back))
	_btn_back.mouse_exited.connect(_on_focusable_mouse_exited.bind(_btn_back))
	_btn_back.focus_entered.connect(_on_card_hover.bind(_btn_back))
	_btn_back.focus_exited.connect(_on_card_unhover.bind(_btn_back))
	_btn_back.pressed.connect(_on_back)
	_interactive_buttons.append(_btn_back)

	_build_cards()
	_setup_controller_focus()

	_flash.color = Color(0, 0, 0, 1)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)

func _unhandled_input(event: InputEvent) -> void:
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

func _build_cards() -> void:
	for child in _cards_row.get_children():
		child.queue_free()

	var unlocked_idx := LevelProgress.get_unlocked_index()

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
			card.add_child(preview)
		else:
			var fallback_bg := ColorRect.new()
			fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			fallback_bg.offset_left = 10.0
			fallback_bg.offset_top = 10.0
			fallback_bg.offset_right = -10.0
			fallback_bg.offset_bottom = -10.0
			fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fallback_bg.color = Color(0.05, 0.06, 0.09, 1.0) if unlocked else Color(0.02, 0.02, 0.03, 1.0)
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
		card.add_child(frame)

		if unlocked:
			var path: String = info["path"]
			card.mouse_entered.connect(_on_focusable_mouse_entered.bind(card))
			card.mouse_exited.connect(_on_focusable_mouse_exited.bind(card))
			card.focus_entered.connect(_on_card_hover.bind(card))
			card.focus_exited.connect(_on_card_unhover.bind(card))
			card.pressed.connect(_on_level_selected.bind(path))
			_interactive_buttons.append(card)
			_unlocked_cards.append(card)
		else:
			card.disabled = true

		_cards_row.add_child(card)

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

func _on_card_unhover(card: BaseButton) -> void:
	card.pivot_offset = card.size * 0.5
	var t := card.create_tween().set_parallel(true)
	t.tween_property(card, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)
	t.tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_level_selected(scene_path: String) -> void:
	_lock()
	_do_fade(func(): get_tree().change_scene_to_file(scene_path))

func _on_back() -> void:
	_lock()
	_do_fade(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))

func _do_fade(callback: Callable) -> void:
	_flash.color = Color(0, 0, 0, 0)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 1.0, 0.25).set_ease(Tween.EASE_IN)
	t.tween_callback(callback)

func _lock() -> void:
	for btn in _interactive_buttons:
		btn.disabled = true
