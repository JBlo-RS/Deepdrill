shader_type canvas_item;

uniform vec4 c_top : source_color = vec4(0.23, 0.14, 0.09, 1.0);
uniform vec4 c_deep : source_color = vec4(0.12, 0.07, 0.05, 1.0);
uniform vec4 c_band : source_color = vec4(0.29, 0.18, 0.13, 1.0);
uniform vec4 c_speck : source_color = vec4(0.42, 0.27, 0.2, 1.0);
uniform float scroll = 0.0;
uniform vec2 size = vec2(720.0, 1280.0);
uniform float glow = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 px = UV * size;
	px.y += scroll;
	vec3 col = mix(c_top.rgb, c_deep.rgb, smoothstep(0.0, 1.0, UV.y));
	float wv = noise(vec2(px.x * 0.004, px.y * 0.002)) * 70.0;
	float b = sin((px.y + wv) * 0.022);
	col = mix(col, c_band.rgb, smoothstep(0.5, 0.95, b) * 0.5);
	float b2 = sin((px.y * 1.7 + wv * 1.3) * 0.031 + 1.7);
	col = mix(col, c_deep.rgb, smoothstep(0.75, 1.0, b2) * 0.35);
	float sp = step(0.8, noise(px * 0.05 + 7.0)) * noise(px * 0.11);
	col = mix(col, c_speck.rgb, sp * 0.35);
	col *= 0.86 + 0.14 * noise(px * 0.012);
	vec2 d = UV - vec2(0.5, 0.45);
	col *= 1.0 - dot(d, d) * 1.1;
	col += c_speck.rgb * glow * (1.0 - length(d) * 1.6) * 0.25;
	COLOR = vec4(col, 1.0);
}
