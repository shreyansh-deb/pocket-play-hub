shader_type canvas_item;

// Native-resolution SDF rounded-rectangle card silhouette shader.
// Uses GPU fwidth() smoothstep AA so tilted/rotated cards stay razor-sharp at 1200x2670.
// Shared across all cards in the same visual state for batched mobile rendering.
uniform vec2 rect_size = vec2(68.0, 96.0);
uniform float shadow_pad = 8.0;
uniform float corner_radius = 13.0;
uniform vec4 fill_color : source_color = vec4(0.875, 0.827, 0.765, 1.0);
uniform vec4 border_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float border_width = 0.0;
uniform vec4 inner_border_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float inner_inset = 7.0;
uniform float inner_width = 1.0;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.24);
uniform float shadow_size = 5.0;
uniform vec2 shadow_offset = vec2(0.0, 2.0);
uniform float sheen_strength : hint_range(0.0, 0.2) = 0.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 total_sz = rect_size + vec2(shadow_pad * 2.0);
	vec2 p = (UV - vec2(0.5)) * total_sz;
	vec2 half_b = max(rect_size * 0.5, vec2(2.0));
	float r = clamp(corner_radius, 0.0, min(half_b.x, half_b.y));

	float d = sd_rounded_box(p, half_b, r);
	float aa = max(fwidth(d) * 0.85, 0.32);

	// Soft grounded SDF drop shadow
	float sh_a = 0.0;
	if (shadow_size > 0.05 && shadow_color.a > 0.001) {
		float d_sh = sd_rounded_box(p - shadow_offset, half_b, r);
		float sh_soft = 1.0 - smoothstep(-0.5, shadow_size, d_sh);
		sh_a = sh_soft * sh_soft * shadow_color.a;
	}

	// Main card body fill
	float fill_mask = 1.0 - smoothstep(-aa, aa, d);
	vec3 body_rgb = fill_color.rgb;

	// Subtle diagonal satin sheen over card surface
	if (sheen_strength > 0.001) {
		vec2 card_uv = (p + half_b) / max(rect_size, vec2(1.0));
		float top_satin = pow(clamp(1.0 - card_uv.y * 1.45, 0.0, 1.0), 1.6) * 0.65;
		float diag = card_uv.x * 0.68 + card_uv.y * 0.52;
		float band = exp(-pow((diag - 0.38) / 0.28, 2.0)) * 0.55;
		body_rgb = mix(body_rgb, vec3(1.0), clamp((top_satin + band) * sheen_strength, 0.0, 0.16));
	}

	// Crisp AA card-back inner decorative frame (zero StyleBox aliasing when rotated)
	if (inner_border_color.a > 0.001 && inner_width > 0.05) {
		vec2 inner_b = max(half_b - vec2(inner_inset), vec2(2.0));
		float inner_r = max(2.0, r - inner_inset * 0.65);
		float d_in = sd_rounded_box(p, inner_b, inner_r);
		float in_outer = 1.0 - smoothstep(-aa, aa, d_in);
		float in_inner = 1.0 - smoothstep(-aa, aa, d_in + inner_width);
		float in_fill = 1.0 - smoothstep(-aa, aa, d_in);
		float in_stroke = clamp(in_outer - in_inner, 0.0, 1.0);
		body_rgb = mix(body_rgb, inner_border_color.rgb, in_fill * inner_border_color.a * 0.20);
		body_rgb = mix(body_rgb, inner_border_color.rgb, in_stroke * inner_border_color.a);
	}

	// Crisp AA outer border (used for selected / lying / subtle contrast edges)
	if (border_color.a > 0.001 && border_width > 0.05) {
		float inner_mask = 1.0 - smoothstep(-aa, aa, d + border_width);
		float stroke = clamp(fill_mask - inner_mask, 0.0, 1.0);
		body_rgb = mix(body_rgb, border_color.rgb, stroke * border_color.a);
	}

	// Luminous vertical specular top rim highlight (selected / hero cards)
	if (rim_alpha > 0.001) {
		float rim_in = 1.0 - smoothstep(-aa, aa, d + 1.2);
		float rim_stroke = clamp(fill_mask - rim_in, 0.0, 1.0);
		float v_grad = smoothstep(0.55, -0.50, p.y / max(half_b.y, 1.0));
		body_rgb = mix(body_rgb, rim_color.rgb, rim_stroke * rim_alpha * v_grad);
	}

	// Premultiplied-safe composite: shadow underneath AA card body
	float body_a = fill_mask * fill_color.a;
	float out_a = body_a + sh_a * (1.0 - body_a);
	vec3 out_rgb = out_a > 0.0001
		? (body_rgb * body_a + shadow_color.rgb * sh_a * (1.0 - body_a)) / out_a
		: vec3(0.0);
	COLOR = vec4(out_rgb, out_a);
}
