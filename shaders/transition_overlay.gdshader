shader_type canvas_item;
render_mode unshaded;

// 0 = off, 1 = solid flash, 2 = discrete 50/50 pixel-art checkerboard crossfade
uniform int mode = 0;
uniform vec4 flash_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D prev_frame : source_color, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 virtual_resolution = vec2(320.0, 180.0);

void fragment() {
	if (mode == 1) {
		COLOR = flash_color;
	} else if (mode == 2) {
		ivec2 px = ivec2(floor(UV * virtual_resolution));
		vec2 snapped_uv = (vec2(px) + 0.5) / virtual_resolution;
		vec4 a = texture(prev_frame, snapped_uv);
		vec4 b = texture(screen_tex, SCREEN_UV);
		// Discrete 50/50 pixel checkerboard on the 320x180 grid (no soupy alpha lerp).
		bool pick_a = ((px.x + px.y) % 2) == 0;
		COLOR = pick_a ? a : b;
	} else {
		discard;
	}
}
