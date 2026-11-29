shader_type canvas_item;

// Bubbling, boiling mud pit. The rect's top band (surface_y px) is heat shimmer over the
// background; below the surface is hot, murky mud with bubbles that rise and pop.

uniform float t = 0.0;                // game time, set from GDScript so it pauses with the game
uniform float surface_y = 14.0;       // where the mud surface sits inside the rect, px
uniform float mud_bottom = 154.0;     // bottom of the rect, px
uniform vec4 mud_dark : source_color = vec4(0.10, 0.09, 0.04, 1.0);
uniform vec4 mud_light : source_color = vec4(0.30, 0.32, 0.13, 1.0);
uniform vec4 heat_color : source_color = vec4(0.80, 0.38, 0.10, 1.0);
uniform float heat_strength = 0.45;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

varying vec2 local;

float hash1(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// Height of the boiling surface at local x.
float surface_at(float x) {
	return surface_y + sin(x * 0.09 + t * 2.0) * 1.8 + sin(x * 0.23 - t * 3.1) * 0.8;
}

// Colour of the mud body, `below` px under the surface.
vec3 mud_color(float below) {
	// murky body, lighter at the surface and darker with depth
	vec3 col = mix(mud_light.rgb, mud_dark.rgb, smoothstep(0.0, 30.0, below));

	// hot water: glows up from the bottom of the pit, pulsing slowly
	float heat = smoothstep(20.0, mud_bottom - surface_y, below) * heat_strength;
	heat *= 0.8 + 0.2 * sin(t * 2.5 + local.x * 0.11);
	col = mix(col, heat_color.rgb, clamp(heat, 0.0, 1.0));

	// bright lip where the mud meets the air
	col += smoothstep(2.0, 0.0, below) * vec3(0.30, 0.30, 0.12);

	// bubbles: columns of bubbles born near the bottom that rise and pop at the surface
	float cw = 16.0;
	float c0 = floor(local.x / cw);
	float glow = 0.0;
	for (int k = -1; k <= 1; k++) {
		for (int j = 0; j < 2; j++) {
			float c = c0 + float(k);
			float seed = c * 1.37 + float(j) * 7.31;
			float h1 = hash1(seed + 0.1);
			float h2 = hash1(seed + 2.3);
			float h3 = hash1(seed + 4.7);
			float p = fract(t * (0.25 + 0.4 * h1) + h2);   // 0 = born, 1 = popped
			float bx = (c + 0.15 + 0.7 * h3) * cw + sin(t * 3.0 + h2 * 20.0) * 1.2;
			float by = mix(mud_bottom - 12.0 - 60.0 * h3, surface_at(bx), p);
			float r = mix(1.3, 2.8, h1);
			float life = smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.92, 1.0, p));
			float bd = length(local - vec2(bx, by));
			glow += smoothstep(r + 0.5, r - 0.5, bd) * life * 0.5;   // bubble body
			glow += smoothstep(0.6, 0.0, abs(bd - r)) * life;        // bubble rim highlight
		}
	}
	col += glow * vec3(0.55, 0.52, 0.28);
	return col;
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	float below = local.y - surface_at(local.x);   // > 0 inside the mud
	if (below < 0.0) {
		// heat shimmer: re-sample the background with a small sideways wobble
		float wob = sin(local.y * 0.7 + t * 6.0 + local.x * 0.06) * 0.0035 * (-below / surface_y);
		COLOR = vec4(texture(screen_tex, SCREEN_UV + vec2(wob, 0.0)).rgb, 1.0);
	} else {
		COLOR = vec4(mud_color(below), 1.0);
	}
}
