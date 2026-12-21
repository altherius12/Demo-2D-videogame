class_name LevelBanner
extends RefCounted

static func setup_intro(host: Node, hold_time: float = 1.6) -> void:
	if not host:
		return

	var level_hud := host.get_node_or_null("LevelHUD") as CanvasLayer
	if level_hud:
		level_hud.visible = true

	var transition_rect := host.get_node_or_null("LevelHUD/TransitionFlash") as ColorRect
	if transition_rect:
		transition_rect.color = Color(0.1, 0.96, 1.0, 0.45)
		var flash_tween := host.create_tween()
		flash_tween.tween_property(transition_rect, "color:a", 0.0, 0.45)

	var banner_label := resolve_banner_label(host)
	var plate_anim := resolve_plate_anim(host, banner_label)
	if not banner_label:
		return

	banner_label.visible = true
	banner_label.modulate = Color.WHITE

	if plate_anim:
		plate_anim.visible = true
		plate_anim.modulate = Color.WHITE
		plate_anim.play(&"idle")
		sync_plate_to_banner(plate_anim, banner_label)
		Callable(LevelBanner, "sync_plate_to_banner").call_deferred(plate_anim, banner_label)

	var banner_tween := host.create_tween()
	banner_tween.tween_interval(hold_time)
	banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.6)
	if plate_anim:
		banner_tween.parallel().tween_property(plate_anim, "modulate:a", 0.0, 0.6)
	banner_tween.tween_callback(func() -> void:
		if is_instance_valid(banner_label):
			banner_label.visible = false
		if plate_anim and is_instance_valid(plate_anim):
			plate_anim.visible = false
			plate_anim.stop()
	)

static func resolve_banner_label(host: Node) -> Label:
	for path in ["LevelHUD/BannerLabel", "LevelHUD/Level_01TEXT", "LevelHUD/Level_02", "LevelHUD/Level_01"]:
		var lbl := host.get_node_or_null(path) as Label
		if lbl:
			return lbl
	return null

static func resolve_plate_anim(host: Node, banner_label: Label = null) -> AnimatedSprite2D:
	var plate := host.get_node_or_null("LevelHUD/PlateAnim") as AnimatedSprite2D
	if not plate and banner_label:
		plate = banner_label.get_node_or_null("PlateAnim") as AnimatedSprite2D
	return plate

static func sync_plate_to_banner(plate_anim: AnimatedSprite2D, banner_label: Label) -> void:
	if not is_instance_valid(plate_anim) or not is_instance_valid(banner_label):
		return
	if plate_anim.get_parent() == banner_label:
		plate_anim.position = banner_label.size * 0.5
	else:
		plate_anim.position = banner_label.position + banner_label.size * 0.5
	plate_anim.scale = Vector2(9.2, 7.0)
