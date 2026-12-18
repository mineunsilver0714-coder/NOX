shader_type spatial;
// 웹(Compatibility)용: 깊이 텍스처 없이 화면 도트화만 (외곽선 없음)
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float target_h = 360.0;
uniform float outline = 0.55;
uniform float edge_rel = 0.06;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 vs = VIEWPORT_SIZE;
	float block = max(1.0, floor(vs.y / target_h + 0.5));
	vec2 px = (floor(FRAGCOORD.xy / block) + 0.5) * block;
	vec2 uv = px / vs;
	// 블록 안 네 점의 평균 (가운데 한 점만 쓰면 카메라가 조금만 움직여도 바닥 무늬가 번쩍번쩍 바뀐다)
	// (GLES3에서는 화면 텍스처를 함수 안에서 읽을 수 없어 여기서 직접 읽는다)
	vec2 o = vec2(block * 0.25) / vs;
	vec3 avg = 0.25 * (textureLod(screen_tex, uv + vec2(-o.x, -o.y), 0.0).rgb + textureLod(screen_tex, uv + vec2(o.x, -o.y), 0.0).rgb
		+ textureLod(screen_tex, uv + vec2(-o.x, o.y), 0.0).rgb + textureLod(screen_tex, uv + vec2(o.x, o.y), 0.0).rgb);
	if (block < 1.5) {
		avg = textureLod(screen_tex, uv, 0.0).rgb;
	}
	ALBEDO = avg;
}
