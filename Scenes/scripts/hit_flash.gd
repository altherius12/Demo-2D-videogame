class_name HitFlash
extends RefCounted

static var _shared_shader: Shader

static func attach(target_sprite: CanvasItem) -> ShaderMaterial:
	if not target_sprite:
		return null
	if _shared_shader == null:
		_shared_shader = Shader.new()
		_shared_shader.code = """shader_type canvas_item;
uniform vec4 flash_color : source_color = vec4(1.0, 0.1, 0.1, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float lum = max(tex.r, max(tex.g, tex.b));
	float mask = smoothstep(0.08, 0.35, lum) * flash_amount;
	tex.rgb = mix(tex.rgb, flash_color.rgb, mask);
	COLOR = tex;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _shared_shader
	target_sprite.material = mat
	return mat

static func play(owner: Node, target_sprite: CanvasItem, mat: ShaderMaterial, prev_tween: Tween, color: Color, intensity: float = 0.95, duration: float = 0.25) -> Tween:
	if not target_sprite or not is_instance_valid(owner):
		return null
	if prev_tween and prev_tween.is_valid():
		prev_tween.kill()
	if mat:
		mat.set_shader_parameter("flash_color", color)
		mat.set_shader_parameter("flash_amount", intensity)
		var tween := owner.create_tween()
		tween.tween_interval(duration * 0.3)
		tween.tween_method(
			func(val: float) -> void:
				if is_instance_valid(mat):
					mat.set_shader_parameter("flash_amount", val),
			intensity,
			0.0,
			duration * 0.7
		)
		return tween
	target_sprite.modulate = color
	var fallback := owner.create_tween()
	fallback.tween_property(target_sprite, "modulate", Color.WHITE, duration)
	return fallback
