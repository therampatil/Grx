shader_type spatial;
render_mode unshaded, cull_front;

uniform sampler2D panorama_tex : source_color, filter_linear, repeat_enable;
uniform sampler2D depth_map : filter_nearest, repeat_enable;
uniform bool use_depth = false;
uniform float depth_min = 0.0;
uniform float depth_max = 1.0;
uniform bool inclusive_max = false;

varying vec3 v_local_dir;

void vertex() {
	v_local_dir = VERTEX;
}

void fragment() {
	vec3 dir = normalize(v_local_dir);
	float phi = atan(dir.x, -dir.z);
	float u = fract(phi / 6.28318530718);
	float lat = asin(clamp(dir.y, -1.0, 1.0));
	float v = 0.5 - lat / 3.14159265359;

	if (use_depth) {
		// Depth PNG encodes 0 = infinitely far, 65535 = 0 m from capture point.
		// Convert to normalized distance (0.0 = closest, 1.0 = infinitely far) so
		// NearLayer < near_max_depth <= MidLayer < mid_max_depth <= FarLayer.
		float depth_normalized = 1.0 - textureLod(depth_map, vec2(u, v), 0.0).r;
		if (depth_normalized < depth_min || (inclusive_max ? depth_normalized > depth_max : depth_normalized >= depth_max)) {
			discard;
		}
	}

	ALBEDO = textureLod(panorama_tex, vec2(u, v), 0.0).rgb;
}
