shader_type canvas_item;
render_mode unshaded;

// Number of discrete tonal levels per RGB channel (2 = 1-bit per channel, 5 = 125-color RGB cube).
uniform int palette_levels : hint_range(2, 32) = 5;
// Strength of the 4x4 Bayer ordered dither relative to one quantization step.
uniform float dither_strength : hint_range(0.0, 1.0) = 0.45;

float bayer4x4(ivec2 p) {
	int x = p.x % 4;
	int y = p.y % 4;
	int idx = y * 4 + x;
	const float matrix[16] = float[16](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	);
	// Center around 0.0 in [-0.5, +0.5) so dithering preserves overall brightness.
	return (matrix[idx] + 0.5) / 16.0 - 0.5;
}

void fragment() {
	// Snap both texture sampling and Bayer matrix coordinates to the 320x180 SubViewport grid
	// so native high-DPI pixels inside each virtual pixel stay uniform and crisp.
	vec2 virtual_res = 1.0 / TEXTURE_PIXEL_SIZE;
	ivec2 max_px = max(ivec2(virtual_res) - ivec2(1), ivec2(0));
	ivec2 virtual_px = clamp(ivec2(floor(UV * virtual_res)), ivec2(0), max_px);
	vec2 snapped_uv = (vec2(virtual_px) + 0.5) * TEXTURE_PIXEL_SIZE;

	vec4 src = texture(TEXTURE, snapped_uv);

	float steps = float(max(palette_levels - 1, 1));
	float step_size = 1.0 / steps;
	float dither = bayer4x4(virtual_px) * step_size * dither_strength;

	vec3 quantized = clamp(round((src.rgb + dither) * steps) / steps, 0.0, 1.0);
	COLOR = vec4(quantized, src.a);
}
