shader_type canvas_item;

// Restrained 1px vertical specular top-rim highlight for floating glass pills & hero cards.
// White 16% at top edge fading cleanly down to White 3% at bottom edge.
uniform vec2 rect_size = vec2(200.0, 48.0);
uniform float corner_radius = 24.0;
uniform float rim_width = 1.0;
uniform float top_alpha : hint_range(0.0, 0.4) = 0.16;
uniform float bottom_alpha : hint_range(0.0, 0.2) = 0.03;
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 sz = max(rect_size, vec2(4.0));
	vec2 p = (UV - vec2(0.5)) * sz;
	float r = clamp(corner_radius, 0.0, min(sz.x, sz.y) * 0.5);
	float d = sd_rounded_box(p, sz * 0.5 - vec2(0.5), max(0.0, r - 0.5));
	// Draw crisp inner rim stroke centered along outer rounded boundary
	float outer_mask = 1.0 - smoothstep(-0.25, 0.75, d);
	float inner_mask = 1.0 - smoothstep(-rim_width - 0.5, -rim_width + 0.5, d);
	float stroke = clamp(outer_mask - inner_mask, 0.0, 1.0);

	float grad_a = mix(top_alpha, bottom_alpha, smoothstep(0.0, 1.0, UV.y));
	COLOR = vec4(rim_color.rgb, stroke * grad_a);
}
