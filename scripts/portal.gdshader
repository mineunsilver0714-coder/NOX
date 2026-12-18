// 포탈 면: 중심에서 번져 나가는 물결과 소용돌이가 일렁인다. 평균 불투명도는 예전 판(0.3)과 같다.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.6, 0.8, 1.0, 1.0);
uniform float base_alpha = 0.3;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ripple = sin(r * 18.0 - TIME * 3.2 + sin(a * 3.0 + TIME) * 0.6) * 0.5 + 0.5;
	float swirl = sin(a * 4.0 + r * 7.0 - TIME * 2.0) * 0.5 + 0.5;
	float k = mix(ripple, swirl, 0.4);
	float edge = 1.0 - smoothstep(0.85, 1.0, r);
	ALBEDO = tint.rgb * (0.85 + 0.5 * k);
	ALPHA = base_alpha * (0.55 + 0.9 * k) * edge;
}
