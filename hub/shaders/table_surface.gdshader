shader_type canvas_item;

// Rich physical tabletop shader with warm overhead lamp falloff, refined felt micro-grain,
// sculptural inner arena ring framing the discard pile, and borderless atmospheric mode for Hub/LAN.
uniform vec4 rail_color : source_color = vec4(0.020, 0.024, 0.043, 1.0);
uniform vec4 trim_color : source_color = vec4(0.455, 0.482, 1.000, 0.24);
uniform vec4 felt_edge : source_color = vec4(0.035, 0.043, 0.071, 1.0);
uniform vec4 felt_center : source_color = vec4(0.075, 0.088, 0.145, 1.0);
uniform float aspect_ratio = 2.18;
uniform float rail_inset = 0.036;
uniform float grain_amount : hint_range(0.0, 0.05) = 0.008;
uniform float show_table_markings : hint_range(0.0, 1.0) = 1.0;
uniform float show_drop_ring : hint_range(0.0, 1.0) = 0.0;
uniform vec2 drop_ring_center = vec2(0.5, 0.44);
uniform float drop_ring_radius = 0.172;
uniform float is_light_mode : hint_range(0.0, 1.0) = 0.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	if (show_table_markings < 0.5) {
		// Pure edge-to-edge atmospheric canvas for HubMain, LanBrowser, RoomLobby (zero stray borders)
		vec2 wash_delta = (UV - vec2(0.5, 0.16)) * vec2(0.92, 1.22);
		float wash_d = clamp(length(wash_delta) * 1.12, 0.0, 1.0);
		vec3 bg_col = mix(felt_center.rgb, felt_edge.rgb, smoothstep(0.0, 1.0, wash_d));
		// Subtle warm top-ambient bloom (dot() avoids expensive pow()/length() ALU per pixel)
		vec2 bv = (UV - vec2(0.5, 0.08)) * vec2(1.0, 1.6);
		float bloom = exp(-dot(bv, bv) * 2.4);
		bg_col += mix(vec3(0.022, 0.018, 0.044), vec3(0.015, 0.015, 0.02), is_light_mode) * bloom * (1.0 - is_light_mode * 0.6);
		COLOR = vec4(clamp(bg_col, 0.0, 1.0), 1.0);
	} else {
		float ar = max(aspect_ratio, 0.5);
		vec2 p = (UV - vec2(0.5, 0.5)) * vec2(ar, 1.0);
		vec2 half_ext = vec2(ar * 0.5 - rail_inset * ar, 0.5 - rail_inset);
		float corner_r = min(half_ext.x, half_ext.y) * 0.42;

		float d = sd_rounded_box(p, half_ext, corner_r);

		// Layered overhead warm lamp falloff centered on play stage
		vec2 spot_center = mix(vec2(0.5, 0.46), drop_ring_center, step(0.05, show_drop_ring));
		vec2 spot_delta = (UV - spot_center) * vec2(0.96, 1.10);
		float spot_dist = clamp(length(spot_delta) * 1.38, 0.0, 1.0);
		vec3 surface_col = mix(felt_center.rgb, felt_edge.rgb, smoothstep(0.0, 1.0, spot_dist));

		// Warm overhead key light bloom inside play stage (kept gentle so cards pop cleanly)
		vec2 lv = (UV - spot_center) * vec2(1.05, 1.15);
		float lamp = exp(-dot(lv, lv) * 4.2);
		surface_col += mix(vec3(0.032, 0.028, 0.046), vec3(0.015, 0.012, 0.008), is_light_mode) * lamp;

		// Soft recessed vignette shadow around outer edge
		float inner_shadow = smoothstep(0.0, -0.068, d);
		surface_col *= mix(0.74, 1.0, inner_shadow);

		float outer_vignette = clamp(length(p) * 0.52, 0.0, 1.0);
		vec3 rim_col = rail_color.rgb * mix(1.03, 0.84, outer_vignette);

		float table_mask = smoothstep(0.004, -0.004, d);
		vec3 col = mix(rim_col, surface_col, table_mask);

		// Soft hairline outer rail seam
		float trim_stroke = 1.0 - smoothstep(0.0010, 0.0034, abs(d - 0.0015));
		col = mix(col, trim_color.rgb, trim_stroke * clamp(trim_color.a * 0.85, 0.0, 0.65));

		if (show_drop_ring > 0.05) {
			// Sculptural inner arena contour (gentle recessed groove + fine highlight)
			float d_inner = sd_rounded_box(p, half_ext - vec2(0.052), max(0.04, corner_r - 0.052));
			float inner_mark = 1.0 - smoothstep(0.0010, 0.0030, abs(d_inner));
			col = mix(col, trim_color.rgb, inner_mark * 0.16 * table_mask);

			// Center discard pile stage ring: recessed tonal well + double concentric sculpted rings
			vec2 rp = (UV - drop_ring_center) * vec2(ar, 1.0);
			float r_dist = length(rp);
			float well_fill = smoothstep(drop_ring_radius * 1.12, drop_ring_radius * 0.15, r_dist);
			float well_rim_shadow = smoothstep(drop_ring_radius * 0.96, drop_ring_radius * 1.04, r_dist) * (1.0 - smoothstep(drop_ring_radius * 1.04, drop_ring_radius * 1.22, r_dist));
			float ring_outer = 1.0 - smoothstep(0.0012, 0.0042, abs(r_dist - drop_ring_radius));
			float ring_inner = 1.0 - smoothstep(0.0008, 0.0028, abs(r_dist - drop_ring_radius * 0.82));
			float ring_diff = (r_dist - drop_ring_radius) / 0.022;
			float ring_halo = exp(-(ring_diff * ring_diff));

			vec3 well_col = mix(felt_center.rgb * 1.24 + vec3(0.018, 0.020, 0.036), felt_center.rgb * 0.97, is_light_mode);
			col = mix(col, well_col, well_fill * 0.72 * show_drop_ring * table_mask);
			col *= mix(1.0, 0.90, well_rim_shadow * (1.0 - is_light_mode) * show_drop_ring * table_mask);
			col = mix(col, trim_color.rgb, ring_halo * 0.10 * show_drop_ring * table_mask);
			col = mix(col, trim_color.rgb, ring_outer * clamp(trim_color.a + 0.18, 0.24, 0.56) * show_drop_ring * table_mask);
			col = mix(col, trim_color.rgb, ring_inner * 0.20 * show_drop_ring * table_mask);
		}

		// Fast trig-free felt micro-grain hash for mobile GPU efficiency
		if (grain_amount > 0.0005) {
			vec3 p3 = fract(vec3(FRAGCOORD.xyx) * 0.1031);
			p3 += dot(p3, p3.yzx + 33.33);
			float noise = fract((p3.x + p3.y) * p3.z) - 0.5;
			col += noise * grain_amount * mix(1.0, 0.45, is_light_mode);
		}

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
