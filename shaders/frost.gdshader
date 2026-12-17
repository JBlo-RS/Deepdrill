shader_type canvas_item;
// Frosted glass backdrop: blurs and tints whatever is behind it.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float lod = 3.5;
uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.06, 0.55);

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.004, 0.0), lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV - vec2(0.004, 0.0), lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.0, 0.003), lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV - vec2(0.0, 0.003), lod).rgb;
	c /= 5.0;
	COLOR = vec4(mix(c, tint.rgb, tint.a), COLOR.a);
}
