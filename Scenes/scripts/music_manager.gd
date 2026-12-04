extends Node

var _player: AudioStreamPlayer
var _current_path: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_player.finished.connect(func() -> void:
		if not _current_path.is_empty():
			_player.play()
	)

func play_track(stream_path: String, volume_db: float = -6.0) -> void:
	if _current_path == stream_path and _player.playing:
		return
	var stream := load(stream_path) as AudioStream
	if not stream:
		push_warning("MusicManager: no se pudo cargar la pista: %s" % stream_path)
		return
	_current_path = stream_path
	_player.stream = stream
	_player.volume_db = volume_db
	_player.play()

func stop_music() -> void:
	_current_path = ""
	if _player:
		_player.stop()
