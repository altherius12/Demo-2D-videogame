extends Control

const PADDING := 10.0

var _wall_rects: Array[Rect2] = []
var _map_bounds: Rect2 = Rect2()
var _has_bounds: bool = false
var _player: Node2D = null
var _portal: Node2D = null
var _pulse: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	call_deferred("_scan_scene")

func _scan_scene() -> void:
	var root := get_tree().current_scene
	if not root:
		return

	_player = get_parent().get_parent() as Node2D
	if not _player:
		_player = get_tree().get_first_node_in_group("player") as Node2D

	_portal = root.get_node_or_null("Portal") as Node2D
	if not _portal:
		_portal = root.get_node_or_null("PortalExit") as Node2D

	_wall_rects.clear()
	_has_bounds = false

	var walls_node := root.get_node_or_null("Walls")
	if walls_node:
		for child in walls_node.get_children():
			if child is CollisionShape2D and child.shape is RectangleShape2D:
				var rect_shape := child.shape as RectangleShape2D
				var half := rect_shape.size * 0.5
				var xf: Transform2D = child.global_transform
				var corners := [
					xf * Vector2(-half.x, -half.y),
					xf * Vector2(half.x, -half.y),
					xf * Vector2(half.x, half.y),
					xf * Vector2(-half.x, half.y),
				]
				var min_p: Vector2 = corners[0]
				var max_p: Vector2 = corners[0]
				for c in corners:
					min_p = min_p.min(c)
					max_p = max_p.max(c)
				var world_rect := Rect2(min_p, max_p - min_p)
				_wall_rects.append(world_rect)
				if not _has_bounds:
					_map_bounds = world_rect
					_has_bounds = true
				else:
					_map_bounds = _map_bounds.merge(world_rect)

	queue_redraw()

func _process(delta: float) -> void:
	_pulse += delta * 5.0
	queue_redraw()

func _world_to_minimap(world_pos: Vector2, map_scale: float, origin: Vector2) -> Vector2:
	return origin + (world_pos - _map_bounds.position) * map_scale

func _draw() -> void:
	# Fondo y borde del minimapa
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.08, 0.82), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.45, 0.55, 0.9), false, 1.5)

	if not _has_bounds or _map_bounds.size.x <= 0.0 or _map_bounds.size.y <= 0.0:
		return

	var avail := size - Vector2(PADDING * 2.0, PADDING * 2.0)
	var map_scale := minf(avail.x / _map_bounds.size.x, avail.y / _map_bounds.size.y)
	var drawn_size := _map_bounds.size * map_scale
	var origin := (size - drawn_size) * 0.5

	# Paredes y forma del mapa
	for r in _wall_rects:
		var top_left := _world_to_minimap(r.position, map_scale, origin)
		var r_size := r.size * map_scale
		draw_rect(Rect2(top_left, r_size.max(Vector2(2.0, 2.0))), Color(0.62, 0.7, 0.8, 0.9), true)

	# Portal (solo cuando aparece / es visible)
	if is_instance_valid(_portal) and _portal.visible:
		var p_pos := _world_to_minimap(_portal.global_position, map_scale, origin)
		var ring_r := 5.5 + sin(_pulse) * 1.2
		draw_circle(p_pos, ring_r, Color(0.95, 0.2, 0.85, 0.35))
		draw_circle(p_pos, 3.5, Color(0.98, 0.28, 0.9, 1.0))

	# Jugador
	if is_instance_valid(_player):
		var pl_pos := _world_to_minimap(_player.global_position, map_scale, origin)
		draw_circle(pl_pos, 4.0, Color(0.1, 0.96, 1.0, 0.35))
		draw_circle(pl_pos, 2.6, Color(0.1, 0.96, 1.0, 1.0))
		draw_circle(pl_pos, 1.1, Color(1.0, 1.0, 1.0, 1.0))
