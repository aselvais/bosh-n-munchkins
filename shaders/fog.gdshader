shader_type canvas_item;

// Low ground mist: domain-warped noise that drifts to the right, thickest at the ground
// and thinning upward. Fades out at both ends of the level.

uniform float t = 0.0;                 // game time, set from GDScript so it pauses with the game
uniform vec2 size = vec2(6400.0, 150.0);
uniform vec4 fog_color : source_color = vec4(0.62, 0.67, 0.80, 1.0);
uniform float density = 0.45;
uniform float blob_scale = 110.0;      // px per noise cell, horizontally

varying vec2 local;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.02 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = local / vec2(blob_scale, blob_scale * 0.6);
	p.x += t * 0.25;                                   // wind
	vec2 warp = vec2(fbm(p * 0.7 + vec2(0.0, t * 0.05)),
					 fbm(p * 0.7 + vec2(5.2, 1.3)));
	float n = fbm(p + warp * 1.8);                     // rolling, billowy shapes

	float h = clamp(local.y / size.y, 0.0, 1.0);      // 0 = top of band, 1 = bottom
	float low = smoothstep(0.15, 1.0, h);
	float a = smoothstep(0.35, 0.8, n) * low * density;
	a *= 0.85 + 0.15 * sin(t * 0.7 + local.x * 0.004); // slow breathing

	float edge = smoothstep(0.0, 120.0, local.x) * smoothstep(size.x, size.x - 120.0, local.x);
	vec3 col = fog_color.rgb * (0.9 + 0.2 * n);
	COLOR = vec4(col, a * edge * fog_color.a);
}
