shader_type spatial;
render_mode unshaded, cull_front;

uniform sampler2D panorama_tex : source_color, filter_linear, repeat_enable;
uniform sampler2D depth_map : filter_nearest, repeat_enable;
uniform sampler2D emissive_mask : filter_linear, repeat_enable;
uniform bool use_depth = false;
uniform bool use_emissive = false;
uniform float depth_min = 0.0;
uniform float depth_max = 1.0;
uniform bool inclusive_max = false;

// Living world simulation uniforms (day/night + weather)
uniform vec3 sun_tint = vec3(1.0, 1.0, 1.0);
uniform float ambient_brightness = 1.0;
uniform float night_emissive_strength = 0.0;
uniform float rain_wetness = 0.0;
uniform float fog_density = 0.0;
uniform vec3 fog_color = vec3(0.65, 0.72, 0.80);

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

	float depth_normalized = 0.85;
	if (use_depth) {
		// Depth PNG encodes 0 = infinitely far, 65535 = 0 m from capture point.
		depth_normalized = 1.0 - textureLod(depth_map, vec2(u, v), 0.0).r;
		if (depth_normalized < depth_min || (inclusive_max ? depth_normalized > depth_max : depth_normalized >= depth_max)) {
			discard;
		}
	}

	vec3 base = textureLod(panorama_tex, vec2(u, v), 0.0).rgb;
	vec3 lit = base * sun_tint * ambient_brightness;

	// Subtle wet asphalt darkening & sky puddle reflection on downward angles during rain
	if (rain_wetness > 0.01) {
		float ground_mask = smoothstep(-0.10, -0.35, dir.y);
		float puddle_shimmer = ground_mask * rain_wetness * 0.24 * (0.5 + 0.5 * sin(u * 90.0) * cos(v * 70.0));
		lit = mix(lit * (1.0 - ground_mask * rain_wetness * 0.22), fog_color * ambient_brightness * 0.82, puddle_shimmer);
	}

	// Emissive window, neon sign, and indoor lamp glow at dusk/night
	if (use_emissive && night_emissive_strength > 0.01) {
		float em = textureLod(emissive_mask, vec2(u, v), 0.0).r;
		vec3 warm_tint = mix(base, vec3(1.0, 0.76, 0.36), 0.45);
		vec3 glow = warm_tint * (0.62 + night_emissive_strength * 0.28) * em * night_emissive_strength;
		lit = max(lit, glow);
	}

	// Distance-weighted atmospheric fog
	if (fog_density > 0.01) {
		float dist_factor = use_depth ? smoothstep(0.15, 0.95, depth_normalized) : 0.82;
		lit = mix(lit, fog_color * max(ambient_brightness, 0.35), clamp(fog_density * dist_factor, 0.0, 0.92));
	}

	ALBEDO = clamp(lit, 0.0, 1.0);
}
