// 빛줄기(거울 퍼즐 광선, 전기 아크): 가운데가 밝고 가장자리는 투명
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform float energy = 3.0;
uniform float flicker = 0.0;
void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.0, 1.0, d);
	float f = 1.0 - flicker * step(0.5, fract(sin(TIME * 40.0 + UV.x * 10.0) * 43.0));
	ALBEDO = tint.rgb * energy;
	ALPHA = core * tint.a * f;
}
