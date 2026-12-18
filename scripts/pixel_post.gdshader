shader_type spatial;
// 3D 화면을 저해상도 픽셀로: 화면을 target_h 줄 높이의 블록으로 나눠 블록 가운데 색을 그대로 쓴다 (Nearest).
// 그 위에 깊이 차이로 1블록 두께 외곽선을 얹어 실루엣이 계단 모양 도트 선이 되게 한다.
// 색·밝기 계산은 건드리지 않는다: 화면 색을 옮겨 오기만 하고, 외곽선만 같은 색을 어둡게 한다.
// 반투명 물체(전조 표시·입자·유리)는 이 판 뒤에 그려져서 매끈하게 남는다 (render_priority 최저).
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float target_h = 360.0;      // 세로 픽셀 수 (360 = 굵은 도트, 540 = 가는 도트)
uniform float outline = 0.55;        // 외곽선 어둡기 (0 = 없음, 1 = 검정)
uniform float edge_rel = 0.06;       // 앞뒤 깊이 차가 이 비율보다 크면 경계

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float lin_depth(float d, vec2 uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv * 2.0 - 1.0, d * 2.0 - 1.0);
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 vs = VIEWPORT_SIZE;
	float block = max(1.0, floor(vs.y / target_h + 0.5));
	vec2 cell = floor(FRAGCOORD.xy / block);
	vec2 px = (cell + 0.5) * block;
	vec2 uv = px / vs;
	// 블록 안 네 점의 평균 (가운데 한 점만 쓰면 카메라가 조금만 움직여도 바닥 무늬가 번쩍번쩍 바뀐다)
	// (GLES3에서는 화면 텍스처를 함수 안에서 읽을 수 없어 여기서 직접 읽는다)
	vec2 o = vec2(block * 0.25) / vs;
	vec3 avg = 0.25 * (textureLod(screen_tex, uv + vec2(-o.x, -o.y), 0.0).rgb + textureLod(screen_tex, uv + vec2(o.x, -o.y), 0.0).rgb
		+ textureLod(screen_tex, uv + vec2(-o.x, o.y), 0.0).rgb + textureLod(screen_tex, uv + vec2(o.x, o.y), 0.0).rgb);
	if (block < 1.5) {
		avg = textureLod(screen_tex, uv, 0.0).rgb;
	}
	vec3 col = avg;
	// 외곽선: 이 블록이 이웃 블록보다 확실히 앞(가까움)이면 그 가장자리를 어둡게 (바깥 실루엣 1블록)
	vec2 st = vec2(block) / vs;
	float c = lin_depth(textureLod(depth_tex, uv, 0.0).r, uv, INV_PROJECTION_MATRIX);
	float e = 0.0;
	float n1 = lin_depth(textureLod(depth_tex, uv + vec2(st.x, 0.0), 0.0).r, uv + vec2(st.x, 0.0), INV_PROJECTION_MATRIX);
	float n2 = lin_depth(textureLod(depth_tex, uv - vec2(st.x, 0.0), 0.0).r, uv - vec2(st.x, 0.0), INV_PROJECTION_MATRIX);
	float n3 = lin_depth(textureLod(depth_tex, uv + vec2(0.0, st.y), 0.0).r, uv + vec2(0.0, st.y), INV_PROJECTION_MATRIX);
	float n4 = lin_depth(textureLod(depth_tex, uv - vec2(0.0, st.y), 0.0).r, uv - vec2(0.0, st.y), INV_PROJECTION_MATRIX);
	float far = max(max(n1, n2), max(n3, n4));
	// 고립 블록 정리: 뒤쪽 이웃이 둘 이상일 때만 선 (도트 선이 자글거리지 않게)
	float cnt = step(c * edge_rel, n1 - c) + step(c * edge_rel, n2 - c) + step(c * edge_rel, n3 - c) + step(c * edge_rel, n4 - c);
	if (far - c > c * edge_rel && cnt >= 1.0 && c < 200.0) {
		e = cnt >= 2.0 ? 1.0 : 0.7;
	}
	ALBEDO = col * (1.0 - outline * e);
}
