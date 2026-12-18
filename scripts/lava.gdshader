// 용암: 흐르는 무늬, 스스로 빛난다 (빨강 예고와 헷갈리지 않게 주황~노랑)
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = wp.xz * 0.6 + vec2(TIME * 0.08, TIME * 0.05);
	float n = sin(uv.x * 3.1 + sin(uv.y * 2.3 + TIME * 0.7)) * 0.5 + 0.5;
	float crust = smoothstep(0.42, 0.62, n);
	vec3 hot = vec3(1.0, 0.6, 0.15) * 1.12;
	vec3 cool = vec3(0.25, 0.08, 0.04);
	ALBEDO = mix(hot, cool, crust);
}
