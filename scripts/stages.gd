class_name Stages
## 발전소 8곳의 지형. 모두 단계 좌표(Kit)로 짓는다.
## 공통: 허브 다리 → 주 경로(암도 1, 기믹) → 보스 구역(x 48) / 오른쪽 아래로 암도 2~8 곁길.
## 돌려주는 값: {"arena": 보스 구역 중심, "top": 높이}

const PK := preload("res://scripts/pickup.gd")


## 구역별 레이아웃 수치. 기본값은 예전(2~8구역)과 똑같고, 확장한 구역만 덮어쓴다.
## Kit(지형), main(보스 구역·암도 계산), map_view(지도)가 모두 여기서 읽는다.
const LAYOUT_DEFAULT := {
	"depth_step": 1.5,        # 암도 한 칸의 높이 차 (Kit.DEPTH_STEP)
	"arena_x": 48.0,          # 보스 구역 중심 (단계 x)
	"arena_size": 15.0,       # 보스 구역 한 변
	"boss_r": 6.5,            # 보스가 움직이는 반경
	"boss_enter": 6.0,        # 이 안에 들어오면 보스가 나온다
	"boss_leave": 18.0,       # 이보다 멀어지면 보스가 물러난다
	"arena_door": null,       # 보스 구역 카메라 쪽(+z) 벽의 숏컷 문: 구역 중심에서의 x 오프셋
	"open_front": false,      # 보스 구역의 카메라 쪽(월드 +Z) 기둥을 낮춘다
	"entrance_w": 4.0,        # 허브 다리(스테이지 첫 구간) 폭
	"entrance_to": 6.0,       # 허브 다리가 끝나는 x
	"road_w": 4.2,            # 들판 길 폭
	"road0_w": 7.0,           # 들판 첫 구간 폭
	"wild_step_mult": 1.0,    # 들판 곁길 발판 크기 배수
	"wild_sector": 0.33,      # 들판 곁길이 부채꼴 밖으로 나가지 않게 하는 비율
	"tiers": [],              # 곁길 발판(암도 2~8) 중심 [x, z]. 비면 tier_line()
	"rests": [],              # 스테이지 안의 쉼터 [x, z] (들판 쉼터는 따로 그린다)
}
## 확장 레이아웃 (1~8구역 공통): 보스 구역 24×24 · x 101.5, 암도 간격 2.5, 넓은 길, 11m 곁길 발판, 중앙 홀 쉼터
const LAYOUT_EXPANDED := {
	"depth_step": 2.5, "arena_x": 101.5, "arena_size": 24.0, "boss_r": 10.5, "boss_enter": 9.0, "boss_leave": 28.0,
	"arena_door": 2.5, "open_front": true, "entrance_w": 14.0, "entrance_to": 8.0,
	"road_w": 8.4, "road0_w": 14.0, "wild_step_mult": 2.2, "wild_sector": 0.4,
	"tiers": [Vector2(18.5, 19.5), Vector2(30.5, 20.0), Vector2(42.5, 20.5), Vector2(57.0, 21.0),
		Vector2(71.5, 21.0), Vector2(83.5, 21.0), Vector2(101.0, 21.0)],
	"rests": [Vector2(12.0, 8.0)],
}
## 구역별로 더 덮어쓸 값 (지금은 없음: 모든 구역이 같은 뼈대를 쓴다)
const LAYOUT := {}


static func layout(i: int) -> Dictionary:
	var d: Dictionary = LAYOUT_DEFAULT.duplicate(true)
	if i >= 0:
		d.merge(LAYOUT_EXPANDED.duplicate(true), true)
	if LAYOUT.has(i):
		d.merge(LAYOUT[i], true)
	if (d["tiers"] as Array).is_empty():
		d["tiers"] = tier_line(0.0)
	return d


## 곁길 발판 위치 (암도 2~8). 바깥쪽으로 갈수록 깊어지고 오른쪽으로 벌어진다.
static func tier_line(wobble := 0.0) -> Array:
	var out := []
	for k in range(2, 9):
		var i := k - 2
		out.append(Vector2(12.5 + i * 4.6, 6.6 + i * 1.5 + sin(i * 1.7) * wobble))
	return out


static func build(k: Kit) -> Dictionary:
	match k.stage:
		0: return _hydro(k)
		1: return _thermal(k)
		2: return _wind(k)
		3: return _solar(k)
		4: return _nuclear(k)
		5: return _geo(k)
		6: return _tidal(k)
	return _fusion(k)


# ---------------------------------------------------------------- 0 수력: 물레방아 계곡

static func _hydro(k: Kit) -> Dictionary:
	# 다층 댐 (암도 간격 2.5m, 보스 구역 24×24 · x 101.5). 단면도는 README 참고.
	#  상층(+3): 댐 마루 광장 · 보스 구역 · 숏컷 착지대   중층(-2.5~-7.5): 곁길 턱   심연(-10~-17.5): 배수 갱도
	var top := 3.0
	var ds := k.depth_step
	k.entrance(0.0)
	var stone := k.shade(0.12)
	# ── 중앙 입체 홀 (앵커: 광장 + 쉼터 + 위쪽 발코니) ──
	k.slab(18.5, 0.0, 0.0, 22.0, 24.0, 4.0, stone)
	k.main.call("add_rest_beacon", k.P(12.0, 8.0, 0.0), k.color)
	k.signpost(12.0, -6.5, 2.2, "%s · 물레방아 계곡\n밝은 길 → 댐 마루 / 반짝이는 아래 → 배수 갱도" % WorldData.PLANTS[k.stage]["name"])
	k.path_light(26.0, -5.0, 0.0)
	k.path_light(26.0, 5.0, 0.0)
	k.photons(18.0, -3.0, 0.0, 4, 1, 3.0)
	k.mob(0, 22.0, 3.0, 0.0)
	k.grass(10.0, -6.0, 0.0, 8, Color(0.35, 0.6, 0.4))
	k.rocks(27.0, 9.0, 0.0, 3, Color(0.35, 0.4, 0.36))
	k.waterwheel(12.0, -14.2, 1.0, 2.2)
	# 발코니(+3): 홀 위를 지나 댐 마루 광장과 이어진다. 홀로 뛰어내리면 루프가 닫힌다(3m, 피해 없음)
	k.slab(20.5, -10.0, top, 26.0, 4.0, 1.0, k.shade(0.2))
	k.photons(14.0, -10.0, top, 3, 2, 2.0)
	# ── 밝은 주 경로: 홀 → 계단 → 댐 마루 광장(전투 거점 1) ──
	k.stairs(29.2, 0.0, 0.0, 33.8, 0.0, top, 10.0)
	k.slab(45.5, 0.0, top, 24.0, 24.0, 6.0, k.shade(0.08))
	k.path_light(36.0, -9.0, top)
	k.path_light(55.0, 9.0, top)
	k.photons(45.5, 0.0, top, 6, 1, 4.5)
	k.mob(0, 41.0, -5.0, top)
	k.mob(0, 50.0, 5.0, top)
	k.mob(1, 47.0, -7.0, top)
	k.mob(1, 53.0, -2.0, top)
	# 댐 본체 (배경, 먼 쪽)
	k.slab(50.0, -16.0, 13.0, 36.0, 3.0, 10.0, k.shade(0.25))
	for i in 5:
		k.pipe(36.0 + i * 6.0, -14.5, 36.0 + i * 6.0, -12.6, top + 1.0 + i * 0.3, 0.3)
	# 수로교 (카메라 쪽, 높이 +3~+10): 뒤에 숨은 턱길을 가린다 → 들어가면 디더로 뚫린다 (Tunic식)
	var aq := k.slab(46.0, 17.0, 10.0, 22.0, 3.0, 7.0, k.shade(0.3))
	k.occluder(aq)
	k.pillar(36.0, 17.0, -2.5 * 2.0, 8.0, 1.2)
	k.pillar(56.0, 17.0, -ds * 4.0, 13.0, 1.2)
	# 숨은 턱길: 광장 가장자리에서 수로교 뒤로 이어진다. 끝에 상자와 큰 광자
	k.slab(46.0, 13.5, top, 20.0, 3.0, 1.0, k.shade(0.22))
	k.chest(37.6, 13.6, top, "flask")
	k.photons(40.0, 13.5, top, 3, 3, 1.0)
	# ── 계단 아래 방수로 광장 (전투 거점 2) ──
	k.stairs(57.8, 0.0, top, 61.2, 0.0, 0.0, 10.0)
	k.slab(73.5, 0.0, 0.0, 24.0, 24.0, 4.0, stone)
	k.path_light(64.0, -9.0, 0.0)
	k.path_light(83.0, 9.0, 0.0)
	k.photons(73.5, -2.0, 0.0, 6, 1, 4.5)
	k.mob(1, 68.0, -6.0, 0.0)
	k.mob(1, 78.0, 6.0, 0.0)
	k.mob(2, 74.0, -4.0, 0.0)
	k.mob(0, 80.0, -8.0, 0.0)
	k.waterwheel(68.0, -14.0, 0.8, 2.4)
	k.waterwheel(80.0, -14.0, 0.8, 2.0)
	# 난간: 아래 배수 갱도가 내려다보인다 (낮은 턱 + 보이지 않는 벽으로 떨어지지 않는다)
	k.slab(75.5, 11.75, 0.6, 19.0, 0.3, 0.6, k.shade(0.35))
	k._invisible_wall(75.5, 11.9, 0.0, 19.0, 0.4)
	k.stairs(85.8, 0.0, 0.0, 89.8, 0.0, top, 10.0)
	var arena := k.arena(top)
	# ── 숏컷 착지대(+3): 배수 갱도 바닥의 상승 전용 승강기가 여기로 올라온다. 문은 이쪽(안)에서만 열린다 ──
	k.slab(104.0, 14.75, top, 8.0, 5.5, 2.0, k.shade(0.15))
	var door := k.gate("s0_bossdoor", 104.0, 12.3, top, 4.4)
	door.rotation.y += PI * 0.5
	var lever := k.device("lever", "s0_bossdoor", 104.0, 16.2, top)
	lever.connect("triggered", Callable(door, "open"))
	k.lift(104.0, 19.0, -ds * 7.0 + 0.5, 104.0, 19.0, top, Vector3(3, 0.5, 3), 5.0, 1.5, 0.0, "up", "s0_valve", "enable")
	# ── 반짝이는 어두운 길: 곁길 (암도 2~8), 한 칸 2.5m. 칸 사이 턱 계단으로 언제나 되돌아올 수 있다 ──
	k.cue(18.5, 13.4, 0.0, Color(0.75, 0.92, 1.0))
	var extras := {
		3: func(x, z, y): k.photons(x - 3.0, z + 3.0, y, 2, 3, 1.0),
		5: func(x, z, y):
			# 심연층 입구 거점(16×16): 배수 밸브. 때리면 아래 검은 물이 빠지고 바닥 다리가 솟는다
			k.device("valve", "s0_valve", x + 3.5, z + 3.5, y)
			k.cue(x + 3.5, z + 3.5, y, Color(0.3, 0.95, 0.9))
			k.mob(1, x - 4.0, z - 3.0, y)
			k.signpost(x + 3.5, z + 6.0, y + 2.4, "배수 밸브"),
		8: func(x, z, y):
			# 소프트 랜딩 최하단: 광자를 많이 떨구는 몹과 영구 수집품(보조 축전기)
			k.mob(1, x - 2.0, z + 3.0, y, 14)
			k.gear("s0_cap_hydro", x - 3.0, z - 3.0, y)
			k.cue(x - 3.0, z - 3.0, y),
	}
	var tl: Array = k.layout["tiers"]
	k.tiers(tl, Vector2(18.5, 12.6), 0.0, 11.0, extras, {5: 16.0}, [8])
	# 검게 고인 물: 암도 6~8 칸을 덮는다 (수위 고정). 밸브를 때리면 배수된다
	k.tide(83.0, 21.0, 0.0, 38.0, 13.0, -11.0, -11.0, 999.0, 0.0, "s0_valve", -20.0)
	# 바닥 숏컷 다리: 7칸 → 8칸 (배수되면 솟는다). 그 전엔 6.5m 틈이라 건널 수 없다
	k.shutter("s0_valve", 92.25, 21.0, -ds * 6.0 - ds * 0.5, Vector3(7.5, 1.0, 4.0), 1, true)
	return {"arena": arena, "top": top}


# ================================================================ 2~8구역 공통 뼈대
## 1구역(수력)과 같은 입체 구조를 구역마다 다른 퍼즐·위험·보상으로 채운다.
##  상층(+3): 발코니 · 위 광장(전투 거점 1) · 보스 구역 · 숏컷 착지대
##  주층(0):  중앙 홀(쉼터) · 아래 광장(전투 거점 2) · 홀↔아래 광장 숏컷 길(레버 문)
##  곁길(-2.5~-17.5): 칸마다 반 칸 계단 / 5칸(16×16)에 구역 스위치 / 7→8칸은 스위치로 이어진다 / 8칸 바닥에 수집품
## sp: switch [종류, id] · link "bridge"|"rotate" · lift "enable"|"reverse" · gear [id, 칸] · short 레버 문 id
##     p2_top 아래 광장 높이 · extras {칸: Callable(x, z, y)} · back 뒤쪽 배경 색

static func _skeleton(k: Kit, sp: Dictionary) -> Dictionary:
	var n := k.stage
	var top := 3.0
	var ds := k.depth_step
	var p2: float = float(sp.get("p2_top", 0.0))
	var floor_c := k.shade(0.12)
	var sw: Array = sp["switch"]
	var sid: String = sw[1]
	k.entrance(0.0)
	# ── 중앙 홀 (앵커: 광장 + 쉼터 + 발코니) ──
	k.slab(18.5, 0.0, 0.0, 22.0, 24.0, 4.0, floor_c)
	k.main.call("add_rest_beacon", k.P(12.0, 8.0, 0.0), k.color)
	k.signpost(12.0, -6.5, 2.2, "%s · %s\n밝은 길 → 위 광장 / 반짝이는 아래 → 심연" % [WorldData.PLANTS[n]["name"], WorldData.PLANTS[n]["area"]])
	k.path_light(26.0, -5.0, 0.0)
	k.path_light(26.0, 5.0, 0.0)
	k.photons(18.0, -3.0, 0.0, 4, 1, 3.0)
	k.mob(0, 22.0, 3.0, 0.0)
	k.slab(20.5, -10.0, top, 26.0, 4.0, 1.0, k.shade(0.2))
	k.photons(14.0, -10.0, top, 3, 2, 2.0)
	# ── 위 광장 (전투 거점 1, +3) ──
	k.stairs(29.2, 0.0, 0.0, 33.8, 0.0, top, 10.0)
	k.slab(45.5, 0.0, top, 24.0, 24.0, 6.0, k.shade(0.08))
	k.path_light(36.0, -9.0, top)
	k.path_light(55.0, 9.0, top)
	k.photons(45.5, 0.0, top, 6, 1, 4.5)
	k.mob(0, 41.0, -5.0, top)
	k.mob(0, 50.0, 5.0, top)
	k.mob(1, 47.0, -7.0, top)
	k.mob(1, 53.0, -2.0, top)
	# 숨은 턱길 (Tunic식): 카메라 쪽 높은 벽(+3~+10)에 가려진다 → 들어가면 벽이 디더로 뚫린다
	var oc := k.slab(46.0, 17.0, 10.0, 22.0, 3.0, 7.0, k.shade(0.3))
	k.occluder(oc)
	k.pillar(36.0, 17.0, -ds * 2.0, 8.0, 1.2)
	k.pillar(56.0, 17.0, -ds * 4.0, 13.0, 1.2)
	var ledge := k.slab(46.0, 13.5, top, 20.0, 3.0, 1.0, k.shade(0.22))
	k.prism_tag(ledge, Vector3(20.0, 1.0, 3.0), "path")
	k.chest(37.6, 13.6, top, "flask")
	k.photons(40.0, 13.5, top, 3, 3, 1.0)
	# ── 아래 광장 (전투 거점 2) ──
	k.stairs(57.8, 0.0, top, 61.2, 0.0, p2, 10.0)
	k.slab(73.5, 0.0, p2, 24.0, 24.0, 4.0, floor_c)
	k.path_light(64.0, -9.0, p2)
	k.path_light(83.0, 9.0, p2)
	k.photons(73.5, -2.0, p2, 6, 1, 4.5)
	k.mob(1, 68.0, -6.0, p2)
	k.mob(1, 78.0, 6.0, p2)
	k.mob(2, 74.0, -4.0, p2)
	k.mob(0, 80.0, -8.0, p2)
	# 난간: 아래 심연이 내려다보인다 (낮은 턱 + 보이지 않는 벽)
	k.slab(75.5, 11.75, p2 + 0.6, 19.0, 0.3, 0.6, k.shade(0.35))
	k._invisible_wall(75.5, 11.9, p2, 19.0, 0.4)
	k.stairs(85.8, 0.0, p2, 89.8, 0.0, top, 10.0)
	var arena := k.arena(top)
	# ── 숏컷 착지대(+3) · 안에서만 열리는 보스 구역 옆문 · 심연 바닥에서 올라오는 승강기 ──
	k.slab(104.0, 14.75, top, 8.0, 5.5, 2.0, k.shade(0.15))
	var door := k.gate("s%d_bossdoor" % n, 104.0, 12.3, top, 4.4)
	door.rotation.y += PI * 0.5
	var lever := k.device("lever", "s%d_bossdoor" % n, 104.0, 16.2, top)
	lever.connect("triggered", Callable(door, "open"))
	var lift_link: String = str(sp.get("lift", "enable"))
	k.lift(104.0, 19.0, -ds * 7.0 + 0.5, 104.0, 19.0, top, Vector3(3, 0.5, 3), 5.0, 1.5, 0.0,
		"up" if lift_link == "enable" else "down", sid, lift_link)
	# ── 홀 ↔ 아래 광장 숏컷 길 (먼 쪽): 아래 광장 쪽 레버로만 문이 열린다 ──
	var short_id: String = str(sp.get("short", "s%d_short" % n))
	k.path(29.0, -13.5, 66.0, -13.5, 0.0, 4.0, k.shade(0.18))
	var sg := k.gate(short_id, 33.0, -13.5, 0.0, 4.2)
	var sl := k.device("lever", short_id, 63.0, -14.6, 0.0)
	sl.connect("triggered", Callable(sg, "open"))
	# ── 곁길 (암도 2~8) ──
	k.cue(18.5, 13.4, 0.0, Color(0.75, 0.92, 1.0))
	var ex: Dictionary = (sp.get("extras", {}) as Dictionary).duplicate()
	var gear: Array = sp.get("gear", [])
	var prev5 = ex.get(5, null)
	ex[5] = func(x, z, y):
		if prev5 != null:
			(prev5 as Callable).call(x, z, y)
		_switch(k, sw, x, z, y)
		k.mob(1, x - 4.0, z - 3.0, y)
	var prev8 = ex.get(8, null)
	ex[8] = func(x, z, y):
		if prev8 != null:
			(prev8 as Callable).call(x, z, y)
		# 소프트 랜딩 최하단: 광자를 많이 떨구는 몹
		k.mob(1, x - 2.0, z + 3.0, y, 14)
		k.cue(x - 3.0, z - 3.0, y)
	if not gear.is_empty():
		var gt: int = int(gear[1])
		var prevg = ex.get(gt, null)
		ex[gt] = func(x, z, y):
			if prevg != null:
				(prevg as Callable).call(x, z, y)
			k.gear(str(gear[0]), x - 3.0, z - 3.0, y)
			if gt < 8:
				k.cue(x - 3.0, z - 3.0, y, Game.GEAR_COLOR["filament"])
	var tl: Array = k.layout["tiers"]
	k.tiers(tl, Vector2(18.5, 12.6), 0.0, 11.0, ex, {5: 16.0}, [8])
	# 7칸 → 8칸: 스위치를 켜면 이어진다 (그 전엔 6.5m 틈)
	if str(sp.get("link", "bridge")) == "rotate":
		k.rot_bridge(sid, 92.25, 21.0, -ds * 6.0 - ds * 0.5, Vector3(7.5, 1.0, 4.0), PI * 0.5, -PI * 0.5)
	else:
		k.shutter(sid, 92.25, 21.0, -ds * 6.0 - ds * 0.5, Vector3(7.5, 1.0, 4.0), 1, true)
	# 균열 벽 (분광 프리즘 "secret"으로 윤곽이 보인다): 3칸 뒤의 작은 방
	var t3: Vector2 = tl[1]
	k.slab(t3.x, 28.6, -ds * 2.0, 4.0, 3.0, 1.0, k.shade(0.3))
	k.device("breakable", "s%d_crack" % n, t3.x, 26.6, -ds * 2.0)
	k.photons(t3.x, 28.8, -ds * 2.0, 3, 3, 0.8)
	return {"arena": arena, "top": top}


## 5칸(심연 입구)의 구역 스위치: 때리면 PuzzleLink로 7→8칸 다리와 승강기가 움직인다
static func _switch(k: Kit, sw: Array, x: float, z: float, y: float) -> void:
	var kind: String = sw[0]
	var sid: String = sw[1]
	var names := {"valve": "보일러 밸브", "rotor": "풍향 로터", "panel": "제어반", "pump": "지열 펌프", "core": "코어 극성", "mirror": "집광 거울"}
	if kind == "mirror":
		# 빛 퍼즐: 광원 → 집광 거울 → 수신기. 거울을 한 번 때려 각도를 맞춘다
		var m := k.device("mirror", "", x - 4.0, z - 5.0, y, 1)
		var rc := k.device("receiver", sid, x - 4.0, z + 5.5, y)
		k.mirror_beam(x - 7.0, z - 5.0, y, 1.0, 0.0, [m], [rc])
		rc.connect("triggered", func(): PuzzleLink.fire(sid, 1))
		k.cue(x - 4.0, z + 5.5, y, Color(0.3, 0.95, 0.9))
	else:
		k.device(kind, sid, x + 3.5, z + 3.5, y)
		k.cue(x + 3.5, z + 3.5, y, Color(0.3, 0.95, 0.9))
	k.signpost(x + 3.5, z + 6.0, y + 2.4, names.get(kind, "스위치"))


## 뒤쪽(먼 쪽) 배경 벽과 기둥: 구역 분위기
static func _backdrop(k: Kit, h := 10.0) -> void:
	k.slab(50.0, -21.0, 3.0 + h, 50.0, 3.0, h + 6.0, k.shade(0.25))


# ---------------------------------------------------------------- 1 화력: 석탄 용광로

static func _thermal(k: Kit) -> Dictionary:
	var r := _skeleton(k, {"switch": ["valve", "s1_boiler"], "gear": ["s1_fil_thermal", 4],
		"extras": {6: func(x, z, y): k.vent("fire", x, z, y, 3.2, 0.5, 1.4),
			7: func(x, z, y): k.vent("fire", x + 2.0, z - 2.0, y, 3.0, 1.2, 1.2)}})
	var top: float = r["top"]
	_backdrop(k)
	# 위 광장: 불기둥과 컨베이어 (불 쪽으로 민다)
	for v in [[40.0, -6.0, 0.0], [40.0, 5.0, 1.2], [47.0, -2.0, 2.4], [52.0, 6.0, 0.6], [52.0, -7.0, 1.8]]:
		k.vent("fire", v[0], v[1], top, 3.6, v[2], 1.3)
	k.belt(45.5, 9.0, top, 6.0, 1.5, -3.2, 0.0)
	for c in [[36.0, -18.0, 9.0], [44.0, -18.5, 11.0], [56.0, -18.0, 10.0]]:
		k.chimney(c[0], c[1], top, c[2])
	k.tank(70.0, -9.0, 0.0, 1.4, 3.5, Color(0.45, 0.3, 0.25))
	k.pipe(64.0, -10.0, 84.0, -10.0, 3.0, 0.3, Color(0.4, 0.3, 0.28))
	# 상승 기류 → 천장 고가 통로: 보일러 밸브를 켜면 통로가 솟는다
	k.updraft(56.0, -9.5, top, 1.3, 7.0, 10.0)
	k.shutter("s1_boiler", 49.5, -9.5, top + 6.0, Vector3(10.0, 0.6, 3.0), 1, true)
	k.photons(48.0, -9.5, top + 6.0, 4, 4, 2.0)
	return r


# ---------------------------------------------------------------- 2 풍력: 바람의 고원

static func _wind(k: Kit) -> Dictionary:
	var r := _skeleton(k, {"switch": ["rotor", "s2_rotor"], "link": "rotate", "gear": ["s2_cap_wind", 8],
		"extras": {6: func(x, z, y): k.wind(x, z, y, 3.0, 3.0, 3.0, -2.6, 0.0, 5.0, 1.8, 1.0),
			7: func(x, z, y): k.windmill(x + 3.0, z + 3.5, y, 4.0, 4, 1.8, 1.2)}})
	var top: float = r["top"]
	_backdrop(k, 6.0)
	# 위 광장: 먼 쪽(낭떠러지)으로 미는 돌풍
	k.wind(45.5, -2.0, top, 5.0, 4.0, 3.0, 0.0, -4.0, 6.0, 2.4, 0.0)
	k.set_meta("gust_at", k.P(45.5, -2.0, top + 0.3))
	for w in [[36.0, -16.0, 8.0], [50.0, -17.0, 10.0], [70.0, -16.0, 9.0]]:
		k.windmill(w[0], w[1], 0.0, w[2], 3, 3.5, 0.6)
	k.grass(18.0, 6.0, 0.0, 10, Color(0.45, 0.7, 0.4))
	# 상승 기류로 떠 있는 섬
	k.updraft(80.0, -8.0, 0.0, 1.3, 8.0, 10.0)
	k.slab(80.0, -2.0, 6.5, 6.0, 6.0, 3.0, k.shade(-0.05))
	k.photons(80.0, -2.0, 6.5, 4, 3, 1.8)
	k.mob(1, 79.0, -1.0, 6.5)
	return r


# ---------------------------------------------------------------- 3 태양광: 거울 정원

static func _solar(k: Kit) -> Dictionary:
	var ds := k.depth_step
	var r := _skeleton(k, {"switch": ["mirror", "s3_deep"], "gear": ["s3_fil_solar", 4],
		"extras": {6: func(x, z, y): k.crystal(x - 3.0, z - 3.0, y, 2.0),
			7: func(x, z, y): k.crystal(x + 3.0, z + 2.0, y, 1.8, Color(1.0, 0.85, 0.6))}})
	var top: float = r["top"]
	# 아래 광장의 빛 퍼즐: 광원 → 거울 1 → 거울 2 → 수신기 → 보스 쪽 계단 문
	var m1 := k.device("mirror", "", 68.0, -8.0, 0.0, 1)
	var m2 := k.device("mirror", "", 68.0, 4.0, 0.0, 1)
	var rc := k.device("receiver", "s3_light", 81.0, 4.0, 0.0)
	k.mirror_beam(62.5, -8.0, 0.0, 1.0, 0.0, [m1, m2], [rc])
	var g := k.gate("s3_light", 85.4, 0.0, 0.0, 10.0)
	rc.triggered.connect(g.open)
	k.signpost(73.5, -1.0, 2.2, "빛을 수신기로", Color(1.0, 0.92, 0.6))
	for i in 5:
		k.solar_panel(36.0 + i * 4.5, -9.5, top)
		k.solar_panel(64.0 + i * 4.0, 9.0, 0.0, PI)
	for c in [[38.0, 8.0], [54.0, -8.0], [20.0, -8.0]]:
		k.crystal(c[0], c[1], top if c[0] > 30.0 else 0.0, 1.4, Color(1.0, 0.9, 0.5))
	# 지하 암흑 미로: 집광 거울로 수신기를 켜면 심연 복도에 불이 영구히 들어오고 숨은 격벽이 열린다
	var tl: Array = k.layout["tiers"]
	for t in range(4, 7):
		var tp: Vector2 = tl[t]
		var l := OmniLight3D.new()
		l.omni_range = 9.0
		l.light_energy = 1.4
		l.light_color = Color(1.0, 0.92, 0.7)
		l.position = k.P(tp.x, tp.y, -ds * (t + 1) + 2.5)
		l.visible = false
		k.world.add_child(l)
		PuzzleLink.listen("s3_deep", func(st: int, _i: bool):
			if is_instance_valid(l):
				l.visible = st % 2 == 1)
	var t5: Vector2 = tl[3]
	k.slab(t5.x + 3.0, 11.0, -ds * 4.0, 4.0, 3.0, 1.0, k.shade(0.3))
	k.shutter("s3_deep", t5.x + 3.0, 12.9, -ds * 4.0 + 3.0, Vector3(4.0, 3.0, 0.6), 1, false)
	k.chest(t5.x + 3.0, 10.8, -ds * 4.0, "photons", 20)
	return r


# ---------------------------------------------------------------- 4 원자력: 냉각탑 지구

static func _nuclear(k: Kit) -> Dictionary:
	var ds := k.depth_step
	var r := _skeleton(k, {"switch": ["panel", "s4_panel"], "gear": ["s4_prism_nuclear", 8],
		"extras": {6: func(x, z, y): k.pool("drain", x + 2.0, z, y, 1.8),
			7: func(x, z, y): k.vent("steam", x - 2.0, z, y, 3.2, 0.4, 1.2)}})
	var top: float = r["top"]
	# 아래 광장: 방사능 바닥 (제어봉 레버를 내리면 꺼진다)
	for p in [[67.0, -4.0, 2.2], [74.0, -6.0, 2.0], [74.0, 3.0, 1.6], [80.0, -1.0, 2.2]]:
		k.pool("drain", p[0], p[1], 0.0, p[2], "s4_rods")
	k.device("lever", "s4_rods", 63.5, 8.0, 0.0)
	k.signpost(63.5, 8.0, 2.6, "제어봉", Color(0.6, 1.0, 0.5))
	k.vent("steam", 42.0, -4.0, top, 3.0, 0.0, 1.2)
	k.vent("steam", 50.0, 4.0, top, 3.0, 1.5, 1.2)
	k.cooling_tower(40.0, -19.0, -1.0, 3.0, 12.0)
	k.cooling_tower(62.0, -20.0, -1.0, 3.6, 14.0)
	k.tank(84.0, -9.0, 0.0, 1.0, 2.6, Color(0.6, 0.62, 0.55))
	# 홀짝 차폐 셔터: 제어반을 때릴 때마다 6칸 방(홀)과 7칸 방(짝)이 엇갈려 열린다
	var tl: Array = k.layout["tiers"]
	for pair in [[4, 1], [5, 0]]:
		var tp: Vector2 = tl[pair[0]]
		var ty: float = -ds * (pair[0] + 1)
		k.slab(tp.x, 28.6, ty, 4.0, 3.0, 1.0, k.shade(0.3))
		k.shutter("s4_panel", tp.x, 26.8, ty + 3.0, Vector3(4.0, 3.0, 0.6), pair[1], false)
		k.photons(tp.x, 28.8, ty, 3, 4, 0.8)
	return r


# ---------------------------------------------------------------- 5 지열: 용암 동굴

static func _geo(k: Kit) -> Dictionary:
	var r := _skeleton(k, {"switch": ["pump", "s5_pump"], "lift": "reverse", "gear": ["s5_prism_geo", 8],
		"extras": {6: func(x, z, y): k.pool("burn", x + 2.0, z - 2.0, y, 1.4),
			7: func(x, z, y): k.vent("geyser", x - 2.5, z + 2.5, y, 3.4, 0.5, 1.0)}})
	var top: float = r["top"]
	# 아래 광장 먼 쪽의 용암 (빠지면 아프고 안전한 곳으로 돌아온다)
	k.lava(73.5, -15.5, -0.9, 20.0, 6.0)
	k.set_meta("lava_safe", k.P(73.5, -8.0, 0.3))
	k.set_meta("lava_in", k.P(73.5, -16.0, -0.4))
	k.rockfall(76.0, 3.0, 0.0, 3.5, 3.0, 2.2, 0.0)
	# 간헐천으로 높은 절벽에
	k.vent("geyser", 53.0, -8.5, top, 3.0, 0.0, 1.0)
	k.slab(43.0, -9.0, top + 4.0, 6.0, 5.0, 4.0, k.shade(0.1))
	k.photons(43.0, -9.0, top + 4.0, 4, 3, 1.8)
	for c in [[20.0, -8.0, 0.0], [38.0, 8.0, top], [66.0, 8.0, 0.0]]:
		k.crystal(c[0], c[1], c[2], 1.8, Color(1.0, 0.55, 0.25))
	_backdrop(k)
	return r


# ---------------------------------------------------------------- 6 조력: 밀물 항구

static func _tidal(k: Kit) -> Dictionary:
	var ds := k.depth_step
	var r := _skeleton(k, {"switch": ["rotor", "s6_turbine"], "gear": ["s6_prism_tidal", 8], "p2_top": -1.0,
		"extras": {4: func(x, z, y): k.mob(0, x - 3.0, z + 2.0, y)}})
	var top: float = r["top"]
	# 아래 광장 = 낮은 부두: 밀물이 드나든다 (물에 안 잠기는 상자 위로 피하기)
	k.tide(73.5, 0.0, 0.0, 24.0, 24.0, -1.8, 0.15, 16.0)
	k.set_meta("tide_at", k.P(73.5, -3.0, -0.7))
	for c in [[66.0, -6.0], [73.5, 6.0], [81.0, -4.0]]:
		k.slab(c[0], c[1], 0.6, 2.0, 2.0, 2.0, Color(0.55, 0.42, 0.3))
	# 해저 수로(암도 6~8): 주기적으로 차오르는 바닷물. 터빈을 때리면 배수되어 고정된다
	k.tide(83.0, 21.0, 0.0, 38.0, 13.0, -19.0, -11.0, 14.0, 0.0, "s6_turbine", -20.0)
	# 등대와 말뚝
	k.deco(k.cyl(1.0, 1.4, 10.0, 10), 40.0, -18.0, top + 5.0, k.mat(Color(0.85, 0.85, 0.82), false))
	k.deco(k.cyl(1.1, 1.1, 1.2, 10), 40.0, -18.0, top + 10.6, Art.glow_material(Color(1.0, 0.9, 0.6), 0.15))
	for i in 6:
		k.pillar(63.0 + i * 4.0, -12.8, -2.0, 2.4, 0.4, Color(0.4, 0.32, 0.25))
	return r


# ---------------------------------------------------------------- 7 핵융합: 플라즈마 회랑

static func _fusion(k: Kit) -> Dictionary:
	var ds := k.depth_step
	var r := _skeleton(k, {"switch": ["core", "s7_core"], "gear": ["s7_fil_fusion", 5],
		"extras": {6: func(x, z, y): k.arc(x - 3.0, z, x + 3.0, z, y, 3.0, 0.6),
			8: func(x, z, y): k.arc(x + 2.0, z - 3.0, x + 2.0, z + 3.0, y, 3.0, 1.4)}})
	var top: float = r["top"]
	# 위 광장: 발목 높이 전기 아크 (점프로 넘는다)
	for i in 3:
		k.arc(38.0 + i * 7.0, -9.0, 38.0 + i * 7.0, 9.0, top, 3.2, i * 1.1)
	# 아래 광장: 엇갈려 움직이는 자기부상 발판 (장식 겸 지름길)
	k.lift(64.0, -9.0, 0.0, 83.0, -9.0, 0.0, Vector3(3.0, 0.5, 3.0), 3.0, 1.0, 0.0)
	k.lift(83.0, 9.0, 0.0, 64.0, 9.0, 0.0, Vector3(3.0, 0.5, 3.0), 3.0, 1.0, 1.5)
	# 코어 극성: 때리면 발판 높이가 뒤바뀐다 (위 발판이 가라앉고 아래 다리가 솟는다)
	k.shutter("s7_core", 92.25, 21.0, -ds * 5.0, Vector3(5.0, 0.8, 4.0), 0, true)
	for i in 4:
		k.deco(k.cyl(0.3, 0.3, 4.0, 8), 38.0 + i * 5.0, -16.0, top + 2.0, Art.glow_material(Color(0.75, 0.5, 1.0), 1.2))
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 3.0
	k.deco(tm, 50.0, -18.0, top + 6.0, k.mat(Color(0.85, 0.55, 0.3), false), Vector3(PI * 0.5, 0, 0))
	return r
