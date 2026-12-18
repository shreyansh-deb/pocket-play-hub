shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.043, 0.208, 0.145, 1.0);
uniform vec4 center_color : source_color = vec4(0.082, 0.353, 0.243, 1.0);
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.28;
uniform float grain_amount : hint_range(0.0, 0.08) = 0.016;

void fragment() {
	vec2 delta = (UV - vec2(0.5, 0.46)) * vec2(1.15, 1.0);
	float dist = clamp(length(delta) * 1.35, 0.0, 1.0);
	float spotlight = smoothstep(1.0, 0.0, dist);
	vec3 col = mix(base_color.rgb, center_color.rgb, spotlight);
	float edge_shade = 1.0 - vignette_strength * pow(dist, 1.65);
	col *= edge_shade;

	float noise = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	col += (noise - 0.5) * grain_amount;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
