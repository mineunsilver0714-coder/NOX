// 바닥에 그리는 공격 범위 표시.
// 흰색 = 패리 가능, 빨강 = 회피만 가능. 안쪽이 차오르다 가장자리에 닿는 순간 공격이 들어온다.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform int shape = 0;          // 0 부채꼴, 1 직사각형, 2 원
uniform float half_angle = 1.0; // 부채꼴 반각(라디안)
uniform float inner = 0.0;      // 부채꼴 안쪽 비움(0~1)
uniform float progress = 0.0;   // 차오름(0~1)
uniform float sweep = 10.0;     // 이 각도까지만 그림(휘두르는 궤적)
uniform float sweep_sign = 1.0; // -1이면 반대쪽부터 그림
uniform float alpha_mult = 1.0;
uniform float base_alpha = 0.1;
uniform float energy = 1.2;

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;  // p.y > 0 이 앞쪽
	float inside = 0.0;
	float edge = 0.0;
	float fillv = 0.0;
	if (shape == 0) {
		float r = length(p);
		float a = atan(p.x, p.y);
		float aa = fwidth(r) * 1.5;
		float in_r = smoothstep(inner - aa, inner, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r));
		float in_a = 1.0 - smoothstep(half_angle - 0.03, half_angle, abs(a));
		float sw = 1.0 - smoothstep(sweep - 0.06, sweep, a * sweep_sign);
		inside = in_r * in_a * sw;
		edge = inside * max(smoothstep(0.86, 0.97, r), smoothstep(half_angle - 0.14, half_angle - 0.02, abs(a)));
		fillv = inside * (1.0 - smoothstep(progress - aa, progress, r));
	} else if (shape == 1) {
		float ax = fwidth(p.x) * 1.5;
		float ay = fwidth(p.y) * 1.5;
		inside = (1.0 - smoothstep(1.0 - ax, 1.0, abs(p.x))) * (1.0 - smoothstep(1.0 - ay, 1.0, abs(p.y)));
		edge = inside * max(smoothstep(0.8, 0.95, abs(p.x)), smoothstep(0.93, 0.99, p.y));
		fillv = inside * (1.0 - step(progress, (p.y + 1.0) * 0.5));
	} else {
		float r = length(p);
		float aa = fwidth(r) * 1.5;
		inside = 1.0 - smoothstep(1.0 - aa, 1.0, r);
		edge = inside * smoothstep(0.86, 0.97, r);
		fillv = inside * (1.0 - smoothstep(progress - aa, progress, r));
	}
	float a = inside * base_alpha + fillv * 0.24 + edge * 0.7;
	ALBEDO = tint.rgb * energy;
	ALPHA = clamp(a * tint.a * alpha_mult, 0.0, 1.0);
}
