// 배경 전용 셰이더: 발전소 가동 수에 따라 채도가 올라간다.
// 몹 색과 빨간 예고는 이 셰이더를 쓰지 않으므로 채도 변화에서 제외된다.
// 발판 가장자리는 어둠 속에서도 희미하게 빛나 낭떠러지가 보이게 한다.
shader_type spatial;

global uniform float world_saturation;
uniform vec3 albedo_color : source_color = vec3(0.6);
uniform float grain = 0.1;
uniform float rim_strength = 0.3;

// 프로시저럴 타일(TileTex): 6종 변형을 월드 칸마다 시드로 골라 가장자리를 섞는다.
// 아틀라스 평균 밝기는 1.0이라 tile_mix를 켜도 장면 밝기는 변하지 않는다. tile_mix = 0이면 이전과 같다.
// 픽셀 아트 AA 샘플링: 선형 필터 + 텍셀 경계만 화면 1픽셀 폭으로 섞는다 (선명함은 유지,
// Nearest로 확대할 때 카메라가 움직이면 텍셀 폭이 들쭉날쭉 바뀌며 바닥이 번쩍이고 떨리던 것을 없앤다)
uniform sampler2D tile_albedo : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D tile_normal : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform float tile_mix = 0.0;
uniform float tile_scale = 0.3333;
uniform float bump = 0.6;
// Tunic식 시점 트릭: 가리는 메시만 디더로 뚫는다(0 = 그대로). 채도 계산과는 무관하다.
uniform float dither_fade = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// p: 타일 좌표 (1 = 타일 한 칸). 이웃 칸 4개를 부드럽게 섞어서 반환한다.
void tile_sample(vec2 p, out vec3 alb, out float spec, out vec2 nrm) {
	vec2 base = floor(p - 0.5);
	vec2 dpx = dFdx(p);
	vec2 dpy = dFdy(p);
	vec3 a = vec3(0.0);
	float s = 0.0;
	vec2 nn = vec2(0.0);
	float wsum = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 cell = base + vec2(float(i & 1), float(i >> 1));
		vec2 d = abs(p - (cell + 0.5));
		float w = (1.0 - smoothstep(0.35, 1.0, d.x)) * (1.0 - smoothstep(0.35, 1.0, d.y));
		float hv = hash21(cell);
		int v = min(int(floor(hv * 6.0)), 5);
		vec2 origin = vec2(float(v % 3), float(v / 3)) / vec2(3.0, 2.0);
		vec2 loc = p - cell;
		vec2 gx = dpx;
		vec2 gy = dpy;
		bool flip = fract(hv * 7.31) > 0.5;
		bool swp = fract(hv * 13.7) > 0.5;
		if (flip) {
			loc.x = -loc.x;
			gx.x = -gx.x;
			gy.x = -gy.x;
		}
		if (swp) {
			loc = loc.yx;
			gx = gx.yx;
			gy = gy.yx;
		}
		vec2 uv = origin + fract(loc) / vec2(3.0, 2.0);
		vec2 tsz = vec2(textureSize(tile_albedo, 0));
		vec2 cellsz = tsz / vec2(3.0, 2.0);
		vec2 tx = fract(loc) * cellsz;
		vec2 fw = max((abs(gx) + abs(gy)) * cellsz, vec2(1e-4));
		vec2 seam = floor(tx + 0.5);
		tx = seam + clamp((tx - seam) / fw, -0.5, 0.5);
		tx = clamp(tx, vec2(0.5), cellsz - 0.5);
		uv = origin + tx / tsz;
		vec4 t = textureGrad(tile_albedo, uv, gx / vec2(3.0, 2.0), gy / vec2(3.0, 2.0));
		vec4 nt = textureGrad(tile_normal, uv, gx / vec2(3.0, 2.0), gy / vec2(3.0, 2.0));
		vec2 n2 = nt.rg * 2.0 - 1.0;
		if (flip) {
			n2.x = -n2.x;
		}
		if (swp) {
			n2 = n2.yx;
		}
		a += t.rgb * 2.0 * w;
		s += t.a * w;
		nn += n2 * w;
		wsum += w;
	}
	alb = a / wsum;
	spec = s / wsum;
	nrm = nn / wsum;
}

void fragment() {
	if (dither_fade > 0.0) {
		ivec2 q = ivec2(FRAGCOORD.xy) % 4;
		int bi = q.x + q.y * 4;
		float bayer = float((bi * 7 + (bi / 4) * 3) % 16) / 16.0;
		if (bayer < dither_fade * 0.75) {
			discard;
		}
	}
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 cell = floor(wp.xz * 3.0) + vec2(floor(wp.y * 3.0));
	float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = albedo_color * (1.0 - grain + n * grain * 2.0);
	float top = step(0.5, wn.y);
	c *= mix(0.55, 1.0, top);  // 윗면은 밝게, 옆면은 어둡게

	// 타일 질감과 노멀 (가까운 곳에서만)
	float tm = tile_mix * (1.0 - smoothstep(34.0, 68.0, length(VERTEX)));
	vec3 an = abs(wn);
	vec3 t1 = vec3(1.0, 0.0, 0.0);
	vec3 t2 = vec3(0.0, 0.0, 1.0);
	vec2 pp = wp.xz;
	if (an.y < an.x || an.y < an.z) {
		if (an.x >= an.z) {
			pp = wp.zy;
			t1 = vec3(0.0, 0.0, 1.0);
			t2 = vec3(0.0, 1.0, 0.0);
		} else {
			pp = wp.xy;
			t1 = vec3(1.0, 0.0, 0.0);
			t2 = vec3(0.0, 1.0, 0.0);
		}
	}
	vec3 talb = vec3(1.0);
	float tspec = 0.0;
	vec2 tn = vec2(0.0);
	if (tm > 0.001) {
		tile_sample(pp * tile_scale, talb, tspec, tn);
		c *= mix(vec3(1.0), talb, tm);
		vec3 nw = normalize(wn + (t1 * tn.x + t2 * tn.y) * bump * tm);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(g), c, clamp(world_saturation, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.7, tspec * tm);

	// BoxMesh UV는 면마다 3x2 칸으로 나뉜다: 칸의 테두리 = 상자의 모서리
	vec2 f = fract(UV * vec2(3.0, 2.0));
	vec2 d = min(f, 1.0 - f) / max(fwidth(f), vec2(1e-4));
	float rim = 1.0 - smoothstep(0.5, 2.5, min(d.x, d.y));
	// 윗면 가장자리(발을 디딜 수 있는 끝)만 뚜렷하게, 옆면 모서리는 아주 희미하게
	EMISSION = vec3(0.75, 0.82, 1.0) * rim * rim_strength * mix(0.12, 1.0, top);
}
