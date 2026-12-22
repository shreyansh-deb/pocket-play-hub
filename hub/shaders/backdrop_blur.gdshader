shader_type canvas_item;

// Fast separable 2-pass Gaussian blur for frosted modal/sheet backdrops on mobile.
// Pass 1: blur_dir = (1.0, 0.0), dim_color.a = 0.0
// Pass 2: blur_dir = (0.0, 1.0), dim_color = vec4(0.02, 0.024, 0.045, 0.58)
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 blur_dir = vec2(1.0, 0.0);
uniform float blur_radius : hint_range(0.0, 16.0) = 10.0;
uniform vec4 dim_color : source_color = vec4(0.02, 0.024, 0.045, 0.0);

void fragment() {
	vec2 step_uv = blur_dir * SCREEN_PIXEL_SIZE * (blur_radius * 0.36);
	vec3 sum = texture(screen_tex, SCREEN_UV).rgb * 0.227027;
	sum += texture(screen_tex, clamp(SCREEN_UV + step_uv * 1.3846, vec2(0.0), vec2(1.0))).rgb * 0.316216;
	sum += texture(screen_tex, clamp(SCREEN_UV - step_uv * 1.3846, vec2(0.0), vec2(1.0))).rgb * 0.316216;
	sum += texture(screen_tex, clamp(SCREEN_UV + step_uv * 3.2308, vec2(0.0), vec2(1.0))).rgb * 0.070270;
	sum += texture(screen_tex, clamp(SCREEN_UV - step_uv * 3.2308, vec2(0.0), vec2(1.0))).rgb * 0.070270;

	vec3 final_col = mix(sum, dim_color.rgb, clamp(dim_color.a, 0.0, 1.0));
	COLOR = vec4(final_col, 1.0);
}
