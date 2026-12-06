extends Node

const SETTINGS_PATH := "user://audio_settings.cfg"

var _player: AudioStreamPlayer
var _current_path: String = ""
var is_paused: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_xbox_ui_bindings()
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_load_settings()
	_player.finished.connect(func() -> void:
		if not _current_path.is_empty() and not is_paused:
			_player.play()
	)

func _ensure_xbox_ui_bindings() -> void:
	# Godot 4.6 no incluye A/B del mando en ui_accept/ui_cancel por defecto
	_add_joy_button_to_action("ui_accept", JOY_BUTTON_A)
	_add_joy_button_to_action("ui_cancel", JOY_BUTTON_B)

func _add_joy_button_to_action(action_name: StringName, button_index: JoyButton) -> void:
	if not InputMap.has_action(action_name):
		return
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button_index
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)

func play_track(stream_path: String, volume_db: float = -6.0) -> void:
	if _current_path == stream_path and (_player.playing or is_paused):
		_player.stream_paused = is_paused
		return
	var stream := load(stream_path) as AudioStream
	if not stream:
		push_warning("MusicManager: no se pudo cargar la pista: %s" % stream_path)
		return
	_current_path = stream_path
	_player.stream = stream
	_player.volume_db = volume_db
	_player.stream_paused = is_paused
	if not is_paused:
		_player.play()

func set_music_paused(paused: bool) -> void:
	is_paused = paused
	if _player:
		if not is_paused and not _player.playing and not _current_path.is_empty():
			_player.play()
		_player.stream_paused = is_paused
	_save_settings()

func toggle_music_paused() -> bool:
	set_music_paused(not is_paused)
	return is_paused

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop_music()

func _exit_tree() -> void:
	stop_music()
	if _player:
		if _player.get_parent() == self:
			remove_child(_player)
		_player.free()
		_player = null

func stop_music() -> void:
	_current_path = ""
	if _player:
		_player.stream_paused = false
		_player.stop()
		_player.stream = null

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_paused", is_paused)
	cfg.save(SETTINGS_PATH)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		is_paused = bool(cfg.get_value("audio", "music_paused", false))
