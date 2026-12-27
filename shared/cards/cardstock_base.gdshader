shader_type canvas_item;

// Unified inheritable physical cardstock SDF shader for Pocket Play (Bluff, UNO, and all future card games).
// Renders 5:7 geometry with ~8.5%-9% GPU fwidth() anti-aliased corners, air-cushion linen weave,
// 1px top-left specular bevel + 1.5px bottom-right cut-edge thickness, configurable sheen (matte_satin
// vs smooth_laminate), clean disabled dark scrim (28% dark multiply + -12% saturation), and dual-layer
// grounded contact + cast drop shadows inside shadow_pad.

uniform vec2 rect_size = vec2(68.0, 96.0);
uniform float shadow_pad = 15.0;
uniform float corner_radius = 6.0;
uniform vec4 fill_color : source_color = vec4(1.0, 0.992, 0.976, 1.0);
uniform vec4 border_color : source_color = vec4(0.84, 0.80, 0.75, 1.0);
uniform float border_width = 1.0;
uniform vec4 inner_border_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float inner_inset = 6.0;
uniform float inner_width = 1.0;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.28);
uniform float shadow_size = 5.5;
uniform vec2 shadow_offset = vec2(0.0, 2.5);
uniform float sheen_strength : hint_range(0.0, 0.2) = 0.025;
uniform float linen_strength : hint_range(0.0, 0.08) = 0.022;
uniform float bevel_strength : hint_range(0.0, 0.5) = 0.22;
uniform float disabled_amount : hint_range(0.0, 1.0) = 0.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 total_sz = rect_size + vec2(shadow_pad * 2.0);
	vec2 p = UV * total_sz - vec2(shadow_pad) - rect_size * 0.5;
	vec2 half_b = rect_size * 0.5;
	float r = clamp(corner_radius, 0.0, min(half_b.x, half_b.y));

	float d = sd_round_box(p, half_b, r);
	float aa = max(fwidth(d), 0.55);
	float card_mask = 1.0 - smoothstep(-aa, aa, d);

	// Dual-layer shadow: tight ambient contact shadow + directional cast drop shadow
	float d_contact = sd_round_box(p - vec2(0.0, 1.0), half_b, r);
	float contact_sh = (1.0 - smoothstep(-aa, max(2.4, shadow_size * 0.45), d_contact)) * shadow_color.a * 0.62;
	float d_cast = sd_round_box(p - shadow_offset, half_b, r);
	float cast_sh = (1.0 - smoothstep(-aa, max(shadow_size, 1.6), d_cast)) * shadow_color.a;
	float sh_alpha = clamp(max(contact_sh, cast_sh), 0.0, 0.85) * (1.0 - card_mask);

	// Procedural air-cushion linen weave locked to card-local space
	float wx = sin(p.x * 2.35 + sin(p.y * 0.65) * 0.45);
	float wy = sin(p.y * 2.35 + sin(p.x * 0.65) * 0.45);
	float weave = (wx * wy) * 0.5;
	float jitter = (hash12(floor(p * 1.4)) - 0.5) * 0.35;
	float grain = (weave + jitter) * linen_strength;

	vec2 uv_card = clamp((p + half_b) / max(rect_size, vec2(1.0)), 0.0, 1.0);
	float diag = clamp(1.0 - abs((uv_card.x * 0.66 + uv_card.y * 0.52) - 0.46) * 1.5, 0.0, 1.0);
	vec3 card_rgb = fill_color.rgb + vec3(grain + diag * sheen_strength);

	// Concentric print border (supports thin cardstock hairline or 6.5% #FFFDF9 UNO border)
	if (border_width > 0.01 && border_color.a > 0.01) {
		float inner_d = d + border_width;
		float border_m = smoothstep(-aa, aa, inner_d);
		vec3 border_rgb = border_color.rgb + vec3(grain * 0.25 + diag * sheen_strength * 0.5);
		card_rgb = mix(card_rgb, border_rgb, border_m * border_color.a);
	}

	// Optional inner hairline / filigree frame
	if (inner_border_color.a > 0.01 && inner_width > 0.01) {
		vec2 ib = max(half_b - vec2(inner_inset), vec2(2.0));
		float ir = max(r - inner_inset * 0.7, 1.5);
		float id = abs(sd_round_box(p, ib, ir));
		float inner_m = 1.0 - smoothstep(inner_width * 0.5 - aa, inner_width * 0.5 + aa, id);
		card_rgb = mix(card_rgb, inner_border_color.rgb, inner_m * inner_border_color.a);
	}

	// 1px top-left specular bevel + 1.5px bottom-right cut-edge thickness
	if (bevel_strength > 0.001) {
		float edge_rim = smoothstep(-1.6 - aa, -0.05, d);
		float tl_w = clamp((1.0 - uv_card.x) * 0.65 + (1.0 - uv_card.y) * 0.85, 0.0, 1.0);
		float br_w = clamp(uv_card.x * 0.65 + uv_card.y * 0.85, 0.0, 1.0);
		card_rgb = mix(card_rgb, vec3(1.0, 0.996, 0.98), edge_rim * tl_w * bevel_strength * 0.65);
		card_rgb *= 1.0 - edge_rim * br_w * (bevel_strength * 0.34);
	}

	// Top edge active rim highlight
	if (rim_alpha > 0.005) {
		float rim_band = smoothstep(-1.5 - aa, 0.0, d) * smoothstep(0.38, 0.0, uv_card.y);
		card_rgb = mix(card_rgb, rim_color.rgb, rim_band * rim_alpha);
	}

	// Clean uniform disabled scrim (~28% dark multiply + -12% saturation across fill & border)
	if (disabled_amount > 0.001) {
		float lum = dot(card_rgb, vec3(0.299, 0.587, 0.114));
		card_rgb = mix(card_rgb, vec3(lum), 0.12 * disabled_amount);
		card_rgb *= (1.0 - 0.28 * disabled_amount);
	}

	vec3 out_rgb = mix(shadow_color.rgb, clamp(card_rgb, 0.0, 1.0), card_mask);
	float out_a = clamp(card_mask * fill_color.a + sh_alpha, 0.0, 1.0);
	COLOR = vec4(out_rgb, out_a);
}
