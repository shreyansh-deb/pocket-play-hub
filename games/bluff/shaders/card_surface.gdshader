shader_type canvas_item;

// Clean coated-satin cardstock surface shader (zero moire striping, zero external textures).
uniform float sheen_intensity : hint_range(0.0, 0.15) = 0.055;
uniform vec4 sheen_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float is_dark : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	// Smooth vertical satin falloff + faint diagonal foil sheen (zero grid moire)
	float top_light = smoothstep(0.62, 0.0, uv.y) * 0.55;
	float diag = uv.x * 0.65 + uv.y * 0.55;
	float band = exp(-pow((diag - 0.34) / 0.26, 2.0)) * 0.60;
	float out_a = clamp((top_light + band) * sheen_intensity * mix(1.0, 1.30, is_dark), 0.0, 0.14);
	COLOR = vec4(sheen_color.rgb, out_a);
}
