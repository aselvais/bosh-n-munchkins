shader_type canvas_item;

// One deck of drifting clouds. Shape is domain-warped noise; the band fades at its top and
// bottom so stacked decks layer like real cloud banks. Parallax comes from the parent node.

uniform float t = 0.0;                 // game time, set from GDScript so it pauses with the game
uniform float drift = 4.0;             // px per second of wind, horizontal
uniform float cloud_scale = 180.0;     // px per noise cell; smaller = puffier clouds
uniform float coverage = 0.5;          // 0 = clear sky, 1 = overcast
uniform float softness = 0.16;
uniform float opacity = 0.6;
uniform float seed = 0.0;
uniform vec2 size = vec2(8000.0, 100.0);
uniform vec4 cloud_color : source_color = vec4(0.36, 0.34, 0.54, 1.0);
uniform vec4 lit_color : source_color = vec4(0.74, 0.70, 0.86, 1.0);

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
		p = p * 2.03 + vec2(11.7, 4.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = (local + vec2(t * drift, 0.0)) / vec2(cloud_scale, cloud_scale * 0.5);
	p += vec2(seed * 37.1, seed * 13.9);
	vec2 warp = vec2(fbm(p * 0.6), fbm(p * 0.6 + vec2(3.1, 7.4)));
	float n = fbm(p + warp * 1.2);

	// cloud body
	float dens = smoothstep(coverage - softness, coverage + softness, n);

	// vertical band: rounded top and bottom edges
	float vy = clamp(local.y / size.y, 0.0, 1.0);
	dens *= smoothstep(0.0, 0.35, vy) * (1.0 - smoothstep(0.65, 1.0, vy));

	// fake sun from above: a cloud is lit where the noise a little higher up is thinner
	float up = fbm(p + vec2(0.0, -0.3));
	float lit = clamp((n - up) * 4.0 + 0.5, 0.0, 1.0);
	vec3 col = mix(cloud_color.rgb, lit_color.rgb, lit);

	COLOR = vec4(col, dens * opacity);
}
