class_name LevelProgress
extends RefCounted

const SAVE_PATH := "user://progress.cfg"
const SECTION := "progress"
const KEY_UNLOCKED := "unlocked_index"
const KEY_COMPLETED := "completed_ids"

const LEVELS: Array[Dictionary] = [
	{
		"id": "tutorial",
		"title": "tutorial",
		"subtitle": "meadow arena",
		"path": "res://Scenes/Tutorial.tscn",
		"preview": "res://Backgrounds/meadow_frame1.png",
	},
	{
		"id": "level_01",
		"title": "level 1",
		"subtitle": "alien planet",
		"path": "res://Scenes/level_01.tscn",
		"preview": "res://Backgrounds/alien_planet_frame1.png",
	},
	{
		"id": "level_02",
		"title": "level 2",
		"subtitle": "sector 02",
		"path": "res://Scenes/level_02.tscn",
		"preview": "res://Backgrounds/neon_alien_night.png",
	},
	{
		"id": "level_03",
		"title": "level 3",
		"subtitle": "final sector",
		"path": "res://Scenes/level_03.tscn",
		"preview": "res://Backgrounds/alien_desert_frame1.png",
	},
]

static func get_unlocked_index() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	var idx := int(cfg.get_value(SECTION, KEY_UNLOCKED, 0))
	return clampi(idx, 0, LEVELS.size() - 1)

static func get_completed_ids() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return PackedStringArray()
	var val = cfg.get_value(SECTION, KEY_COMPLETED, PackedStringArray())
	if val is PackedStringArray:
		return val
	if val is Array:
		var out := PackedStringArray()
		for item in val:
			out.append(str(item))
		return out
	return PackedStringArray()

static func is_level_unlocked(index: int) -> bool:
	return index >= 0 and index <= get_unlocked_index()

static func is_level_completed(level_id: String) -> bool:
	return level_id in get_completed_ids()

static func unlock_for_scene(scene_path: String) -> void:
	for i in range(LEVELS.size()):
		if LEVELS[i]["path"] == scene_path:
			_save_progress(maxi(get_unlocked_index(), i), LEVELS[i - 1]["id"] if i > 0 else "")
			return

static func mark_completed(scene_path: String) -> void:
	for i in range(LEVELS.size()):
		if LEVELS[i]["path"] == scene_path:
			var next_idx := mini(i + 1, LEVELS.size() - 1)
			_save_progress(maxi(get_unlocked_index(), next_idx), LEVELS[i]["id"])
			return

static func _save_progress(unlocked_index: int, completed_id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value(SECTION, KEY_UNLOCKED, clampi(unlocked_index, 0, LEVELS.size() - 1))
	var completed := get_completed_ids()
	if not completed_id.is_empty() and not (completed_id in completed):
		completed.append(completed_id)
	cfg.set_value(SECTION, KEY_COMPLETED, completed)
	cfg.save(SAVE_PATH)
