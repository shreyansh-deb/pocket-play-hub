shader_type canvas_item;

uniform vec4 rail_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 trim_color : source_color = vec4(0.22, 0.25, 0.40, 1.0);
uniform vec4 felt_edge : source_color = vec4(0.043, 0.051, 0.078, 1.0);
uniform vec4 felt_center : source_color = vec4(0.075, 0.086, 0.133, 1.0);
uniform float aspect_ratio = 2.18;
uniform float rail_inset = 0.036;
uniform float grain_amount : hint_range(0.0, 0.06) = 0.014;
uniform float show_drop_ring : hint_range(0.0, 1.0) = 0.0;
uniform vec2 drop_ring_center = vec2(0.5, 0.46);
uniform float drop_ring_radius = 0.135;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float ar = max(aspect_ratio, 0.5);
	vec2 p = (UV - vec2(0.5, 0.5)) * vec2(ar, 1.0);
	vec2 half_ext = vec2(ar * 0.5 - rail_inset * ar, 0.5 - rail_inset);
	float corner_r = min(half_ext.x, half_ext.y) * 0.42;

	float d = sd_rounded_box(p, half_ext, corner_r);

	// Overhead warm spotlight gradient on the inner tabletop surface
	vec2 spot_delta = (UV - vec2(0.5, 0.44)) * vec2(1.15, 1.0);
	float spot_dist = clamp(length(spot_delta) * 1.4, 0.0, 1.0);
	vec3 surface_col = mix(felt_center.rgb, felt_edge.rgb, smoothstep(0.0, 1.0, spot_dist));

	// Subtle inner rail drop shadow onto the felt
	float inner_shadow = smoothstep(0.0, -0.055, d);
	surface_col *= mix(0.72, 1.0, inner_shadow);

	// Outer rail with soft edge depth
	float outer_vignette = clamp(length(p) * 0.55, 0.0, 1.0);
	vec3 rim_col = rail_color.rgb * mix(1.06, 0.82, outer_vignette);

	// Anti-aliased blend from table surface -> rail
	float table_mask = smoothstep(0.004, -0.004, d);
	vec3 col = mix(rim_col, surface_col, table_mask);

	// Crisp stitched/metallic trim line right along inner rim
	float trim_line = 1.0 - smoothstep(0.0018, 0.0055, abs(d - 0.002));
	col = mix(col, trim_color.rgb, trim_line * 0.62);

	// Optional subtle center Card Drop Ring on the table screen
	if (show_drop_ring > 0.05) {
		vec2 rp = (UV - drop_ring_center) * vec2(ar, 1.0);
		float r_dist = length(rp);
		float ring_stroke = 1.0 - smoothstep(0.0015, 0.005, abs(r_dist - drop_ring_radius));
		float ring_fill = smoothstep(drop_ring_radius, 0.0, r_dist);
		col = mix(col, col * 1.07, ring_fill * show_drop_ring * 0.55 * table_mask);
		col = mix(col, trim_color.rgb, ring_stroke * 0.34 * show_drop_ring * table_mask);
	}

	// Fine felt / matte grain
	float noise = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	col += (noise - 0.5) * grain_amount;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
