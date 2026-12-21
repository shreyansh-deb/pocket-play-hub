shader_type canvas_item;

// Perspective Y-axis card flip shader for SubViewport/TextureRect cards.
// flip_progress: 0.0 = face-down (0°), 0.5 = edge-on (90°), 1.0 = face-up (180°).
uniform float flip_progress : hint_range(0.0, 1.0) = 1.0;
uniform float perspective_strength : hint_range(0.0, 0.35) = 0.18;

void fragment() {
	float angle = flip_progress * 3.14159265;
	float cos_a = abs(cos(angle));
	float sin_a = sin(angle);
	float half_w = max(cos_a, 0.012);

	float cx = UV.x - 0.5;
	float side_sign = (flip_progress < 0.5) ? 1.0 : -1.0;
	float persp_y = 1.0 + (cx * side_sign * sin_a * perspective_strength * 2.0);
	float sample_x = (cx / half_w) + 0.5;
	float sample_y = ((UV.y - 0.5) / max(persp_y, 0.65)) + 0.5;

	if (sample_x < 0.0 || sample_x > 1.0 || sample_y < 0.0 || sample_y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, vec2(sample_x, sample_y));
		float shade = mix(0.68, 1.0, smoothstep(0.0, 0.85, cos_a));
		float rim = (1.0 - smoothstep(0.0, 0.22, cos_a)) * 0.18;
		COLOR = vec4(clamp(tex.rgb * shade + vec3(rim), 0.0, 1.0), tex.a);
	}
}
