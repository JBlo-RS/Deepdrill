shader_type canvas_item;
// Cave wall: warped rock relief lit by a soft top light plus up to two
// moving point lights (the drill and a boss). Mineral flecks glint near light.

uniform vec4 c_top : source_color = vec4(0.23, 0.14, 0.09, 1.0);
uniform vec4 c_deep : source_color = vec4(0.12, 0.07, 0.05, 1.0);
uniform vec4 c_band : source_color = vec4(0.29, 0.18, 0.13, 1.0);
uniform vec4 c_speck : source_color = vec4(0.42, 0.27, 0.2, 1.0);
uniform float scroll = 0.0;
uniform vec2 size = vec2(720.0, 1280.0);
uniform float glow = 0.0;
uniform float time = 0.0;
uniform float dim = 1.0;
uniform vec2 light_pos = vec2(360.0, 700.0);
uniform vec4 light_col : source_color = vec4(0.21, 0.95, 0.86, 1.0);
uniform float light_r = 460.0;
uniform float light_e = 0.0;
uniform vec2 light2_pos = vec2(360.0, 400.0);
uniform vec4 light2_col : source_color = vec4(1.0, 0.5, 0.3, 1.0);
uniform float light2_r = 520.0;
uniform float light2_e = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

vec3 point_light(vec3 n, vec2 px, vec2 lp, vec4 lc, float lr, float le) {
	if (le <= 0.0) {
		return vec3(0.0);
	}
	vec2 d = lp - px;
	float att = pow(clamp(1.0 - length(d) / lr, 0.0, 1.0), 2.0) * le;
	vec3 L = normalize(vec3(d, 140.0));
	float diff = max(dot(n, L), 0.0);
	return lc.rgb * (diff * 0.85 + 0.12) * att;
}

void fragment() {
	vec2 px = UV * size;
	vec2 wp = vec2(px.x, px.y + scroll);
	vec2 p = wp * 0.0062;
	float w = noise(p * 0.55 + 4.0);
	float h = fbm(p + vec2(w * 1.6, w * 0.9));
	float strata = sin((wp.y * 0.011 + w * 2.6));
	h += 0.1 * smoothstep(0.55, 1.0, strata);
	vec3 n = normalize(vec3(-dFdx(h) * 42.0, -dFdy(h) * 42.0, 1.0));

	vec3 base = mix(c_top.rgb, c_deep.rgb, smoothstep(0.0, 1.0, UV.y));
	base = mix(base, c_band.rgb, smoothstep(0.6, 1.0, strata) * 0.35);
	base *= mix(0.55, 1.15, h);

	vec3 L0 = normalize(vec3(-0.45, -0.7, 0.65));
	float amb = 0.55 + 0.6 * max(dot(n, L0), 0.0);
	vec3 col = base * amb;

	vec3 pl = point_light(n, px, light_pos, light_col, light_r, light_e);
	vec3 pl2 = point_light(n, px, light2_pos, light2_col, light2_r, light2_e);
	col += base * (pl + pl2) * 2.2 + (pl + pl2) * 0.08;

	// Round mineral flecks: one candidate per 26px cell, a third of cells used.
	vec2 cell = floor(wp / 26.0);
	vec2 cp = (cell + 0.2 + 0.6 * vec2(hash(cell), hash(cell + 3.1))) * 26.0;
	float on = step(0.66, hash(cell + 9.7));
	float rad = 1.2 + 2.4 * hash(cell + 5.3);
	float sp = on * smoothstep(rad, rad * 0.25, length(wp - cp));
	float lit = length(pl + pl2);
	float tw = 0.55 + 0.45 * sin(time * 3.0 + hash(cell) * 40.0);
	col += c_speck.rgb * sp * (0.12 + lit * 2.2 * tw);

	vec2 d = UV - vec2(0.5, 0.48);
	col *= 1.0 - dot(d * vec2(1.25, 1.0), d * vec2(1.25, 1.0)) * 1.25;
	col += c_speck.rgb * glow * max(0.0, 1.0 - length(d) * 1.7) * 0.18;
	COLOR = vec4(col * dim, 1.0);
}
