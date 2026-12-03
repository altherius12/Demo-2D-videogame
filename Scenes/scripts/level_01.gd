extends Node2D

@export var banner_hold_time: float = 1.6

@onready var banner_label: Label = get_node_or_null("LevelHUD/BannerLabel") as Label
@onready var transition_rect: ColorRect = get_node_or_null("LevelHUD/TransitionFlash") as ColorRect

func _ready() -> void:
	if transition_rect:
		transition_rect.color = Color(0.1, 0.96, 1.0, 0.45)
		var flash_tween := create_tween()
		flash_tween.tween_property(transition_rect, "color:a", 0.0, 0.45)

	if banner_label:
		banner_label.modulate = Color.WHITE
		var banner_tween := create_tween()
		banner_tween.tween_interval(banner_hold_time)
		banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.6)
