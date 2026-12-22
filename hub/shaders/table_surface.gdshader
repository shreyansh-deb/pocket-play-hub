shader_type canvas_item;

uniform vec4 rail_color : source_color = vec4(0.020, 0.024, 0.043, 1.0);
uniform vec4 trim_color : source_color = vec4(0.455, 0.482, 1.000, 0.24);
uniform vec4 felt_edge : source_color = vec4(0.035, 0.043, 0.071, 1.0);
uniform vec4 felt_center : source_color = vec4(0.067, 0.082, 0.141, 1.0);
uniform float aspect_ratio = 2.18;
uniform float rail_inset = 0.036;
uniform float grain_amount : hint_range(0.0, 0.05) = 0.004;
uniform float show_table_markings : hint_range(0.0, 1.0) = 1.0;
uniform float show_drop_ring : hint_range(0.0, 1.0) = 0.0;
uniform vec2 drop_ring_center = vec2(0.5, 0.44);
uniform float drop_ring_radius = 0.165;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	// Clean edge-to-edge atmospheric gradient for non-table screens (HubMain, LanBrowser, RoomLobby)
	if (show_table_markings < 0.5) {
		vec2 wash_delta = (UV - vec2(0.5, 0.18)) * vec2(0.95, 1.25);
		float wash_d = clamp(length(wash_delta) * 1.15, 0.0, 1.0);
		vec3 bg_col = mix(felt_center.rgb, felt_edge.rgb, smoothstep(0.0, 1.0, wash_d));
		COLOR = vec4(clamp(bg_col, 0.0, 1.0), 1.0);
	} else {
		float ar = max(aspect_ratio, 0.5);
		vec2 p = (UV - vec2(0.5, 0.5)) * vec2(ar, 1.0);
		vec2 half_ext = vec2(ar * 0.5 - rail_inset * ar, 0.5 - rail_inset);
		float corner_r = min(half_ext.x, half_ext.y) * 0.44;

		float d = sd_rounded_box(p, half_ext, corner_r);

		// Soft radial overhead illumination centered on play zone
		vec2 spot_center = mix(vec2(0.5, 0.46), drop_ring_center, step(0.05, show_drop_ring));
		vec2 spot_delta = (UV - spot_center) * vec2(1.05, 1.18);
		float spot_dist = clamp(length(spot_delta) * 1.45, 0.0, 1.0);
		vec3 surface_col = mix(felt_center.rgb, felt_edge.rgb, smoothstep(0.0, 1.0, spot_dist));

		// Subtle inner rail drop shadow onto play surface
		float inner_shadow = smoothstep(0.0, -0.050, d);
		surface_col *= mix(0.76, 1.0, inner_shadow);

		// Restrained outer surround
		float outer_vignette = clamp(length(p) * 0.50, 0.0, 1.0);
		vec3 rim_col = rail_color.rgb * mix(1.04, 0.86, outer_vignette);

		// Smooth play surface -> rail transition
		float table_mask = smoothstep(0.004, -0.004, d);
		vec3 col = mix(rim_col, surface_col, table_mask);

		// Thin low-opacity stadium rail line respecting trim_color.a
		float trim_stroke = 1.0 - smoothstep(0.0012, 0.0036, abs(d - 0.0015));
		col = mix(col, trim_color.rgb, trim_stroke * clamp(trim_color.a, 0.0, 0.85));

		// Secondary subtle inner geometric table apron marking on BluffTable
		if (show_drop_ring > 0.05) {
			float d_inner = sd_rounded_box(p, half_ext - vec2(0.055), max(0.04, corner_r - 0.055));
			float inner_mark = 1.0 - smoothstep(0.0010, 0.0028, abs(d_inner));
			col = mix(col, trim_color.rgb, inner_mark * 0.16 * table_mask);

			// Center discard drop-zone ring (subtle fill lift + crisp thin perimeter stroke)
			vec2 rp = (UV - drop_ring_center) * vec2(ar, 1.0);
			float r_dist = length(rp);
			float ring_fill = smoothstep(drop_ring_radius, drop_ring_radius * 0.15, r_dist);
			float ring_stroke = 1.0 - smoothstep(0.0012, 0.0036, abs(r_dist - drop_ring_radius));
			col = mix(col, felt_center.rgb * 1.14 + vec3(0.012, 0.016, 0.028), ring_fill * 0.55 * show_drop_ring * table_mask);
			col = mix(col, trim_color.rgb, ring_stroke * clamp(trim_color.a + 0.12, 0.16, 0.50) * show_drop_ring * table_mask);
		}

		if (grain_amount > 0.001) {
			float noise = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
			col += (noise - 0.5) * grain_amount;
		}

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
