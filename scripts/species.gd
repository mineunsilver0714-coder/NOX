class_name Species
## 몹 24종의 성격. role: 0 약 / 1 중 / 2 강 (체력·공격력 기본값이 정해진다)
## move: walk 걷기 / hop 뛰기 / side 옆걸음으로 맴돌기 / fly 날기 / still 제자리 / ambush 숨어 있다 나타남
## attacks: kind = melee 근접 부채꼴 / breath 화염 / spin 회전 / pulse 전기 고리 / slam 내려찍기 /
##          shoot 탄 / beam 광선 / lunge 돌진 / roll 굴러 돌진 / dive 급강하 / blink 순간이동 후 공격
## red = 빨간 예고(회피만)일 확률

const BY_STAGE := [
	["moss_drop", "sluice_crab", "turbine_turtle"],
	["soot", "coal_goblin", "bellows"],
	["dandelion", "vane_bird", "windmill_knight"],
	["mirror_beetle", "sunflower", "prism"],
	["decay_tick", "hazmat", "control_rod"],
	["fire_snail", "ash_bat", "obsidian"],
	["barnacle", "jellyfish", "anchor_crab"],
	["flare", "coil_worm", "tokamak"],
]

const DATA := {
	"moss_drop": {"role": 0, "move": "hop", "speed": 3.4, "px": 0.068, "h": 0.9, "r": 0.35, "eyes": Color(0.85, 1.0, 0.9),
		"attacks": [{"kind": "melee", "reach": 1.6, "half": 1.1}]},
	"sluice_crab": {"role": 1, "move": "side", "speed": 3.0, "px": 0.068, "h": 1.0, "r": 0.5, "eyes": Color(1, 1, 0.8),
		"attacks": [{"kind": "melee", "reach": 1.9, "half": 1.0}]},
	"turbine_turtle": {"role": 2, "move": "walk", "speed": 1.8, "px": 0.07, "h": 1.2, "r": 0.65, "eyes": Color(1, 1, 1), "shell": true,
		"attacks": [{"kind": "melee", "reach": 2.1, "half": 0.9}, {"kind": "spin", "radius": 2.6, "w": 0.5}]},
	"soot": {"role": 0, "move": "hop", "speed": 3.8, "px": 0.068, "h": 0.9, "r": 0.35, "eyes": Color(1, 0.7, 0.3),
		"attacks": [{"kind": "melee", "reach": 1.5, "half": 1.2}]},
	"coal_goblin": {"role": 1, "move": "walk", "speed": 2.8, "px": 0.07, "h": 1.3, "r": 0.4, "eyes": Color(1, 1, 0.8), "keep": 4.5,
		"attacks": [{"kind": "shoot", "count": 1, "speed": 8.0, "w": 1.0}, {"kind": "melee", "reach": 1.8, "half": 1.0, "w": 0.6}]},
	"bellows": {"role": 2, "move": "walk", "speed": 1.7, "px": 0.072, "h": 1.6, "r": 0.7, "eyes": Color(1, 0.7, 0.3),
		"attacks": [{"kind": "breath", "reach": 3.4, "half": 0.5}, {"kind": "melee", "reach": 2.0, "half": 1.0, "w": 0.6}]},
	"dandelion": {"role": 0, "move": "fly", "hover": 1.1, "speed": 2.6, "px": 0.066, "h": 0.8, "r": 0.35, "eyes": Color(1, 1, 1),
		"attacks": [{"kind": "dive", "reach": 1.3}]},
	"vane_bird": {"role": 1, "move": "fly", "hover": 2.4, "speed": 3.2, "px": 0.07, "h": 0.8, "r": 0.4, "eyes": Color(1, 1, 0.8),
		"attacks": [{"kind": "dive", "reach": 1.5}]},
	"windmill_knight": {"role": 2, "move": "walk", "speed": 2.0, "px": 0.075, "h": 1.8, "r": 0.6, "eyes": Color(0.8, 1, 1),
		"attacks": [{"kind": "spin", "radius": 2.6}, {"kind": "lunge", "length": 5.0, "width": 1.4}]},
	"mirror_beetle": {"role": 0, "move": "walk", "speed": 3.0, "px": 0.066, "h": 0.8, "r": 0.4, "eyes": Color(1, 1, 1), "armor": 1,
		"attacks": [{"kind": "melee", "reach": 1.6, "half": 1.1}]},
	"sunflower": {"role": 1, "move": "still", "speed": 0.0, "px": 0.072, "h": 1.6, "r": 0.4, "eyes": Color(0.3, 0.2, 0.05), "range": 9.0,
		"attacks": [{"kind": "beam", "length": 9.0, "width": 0.9}]},
	"prism": {"role": 2, "move": "walk", "speed": 1.9, "px": 0.072, "h": 1.7, "r": 0.6, "eyes": Color(1, 1, 1), "keep": 3.5,
		"attacks": [{"kind": "shoot", "count": 3, "spread": 0.35, "speed": 7.0}, {"kind": "slam", "radius": 2.2, "w": 0.6}]},
	"decay_tick": {"role": 0, "move": "walk", "speed": 4.0, "px": 0.066, "h": 0.7, "r": 0.35, "eyes": Color(1, 1, 1), "explode": true,
		"attacks": [{"kind": "melee", "reach": 1.5, "half": 1.1}]},
	"hazmat": {"role": 1, "move": "fly", "hover": 0.3, "speed": 2.4, "px": 0.07, "h": 1.4, "r": 0.4, "eyes": Color(0.55, 1, 0.45),
		"attacks": [{"kind": "blink", "reach": 1.8, "half": 1.1}, {"kind": "melee", "reach": 1.8, "half": 1.1, "w": 0.5}]},
	"control_rod": {"role": 2, "move": "walk", "speed": 1.6, "px": 0.075, "h": 1.8, "r": 0.7, "eyes": Color(0.6, 1, 0.5), "pool": "drain",
		"attacks": [{"kind": "slam", "radius": 2.6}, {"kind": "melee", "reach": 2.0, "half": 1.0, "w": 0.6}]},
	"fire_snail": {"role": 0, "move": "walk", "speed": 1.6, "px": 0.068, "h": 0.8, "r": 0.4, "eyes": Color(1, 0.8, 0.4), "trail": true,
		"attacks": [{"kind": "melee", "reach": 1.5, "half": 1.0}]},
	"ash_bat": {"role": 1, "move": "fly", "hover": 2.0, "speed": 3.6, "px": 0.068, "h": 0.7, "r": 0.35, "eyes": Color(1, 0.7, 0.3),
		"attacks": [{"kind": "dive", "reach": 1.4}]},
	"obsidian": {"role": 2, "move": "walk", "speed": 2.0, "px": 0.072, "h": 1.2, "r": 0.65, "eyes": Color(1, 0.8, 0.5),
		"attacks": [{"kind": "roll", "length": 7.0, "width": 1.6}, {"kind": "melee", "reach": 1.9, "half": 1.0, "w": 0.6}]},
	"barnacle": {"role": 0, "move": "ambush", "speed": 0.0, "px": 0.068, "h": 1.0, "r": 0.45, "eyes": Color(1, 1, 1),
		"attacks": [{"kind": "melee", "reach": 1.9, "half": 1.3}]},
	"jellyfish": {"role": 1, "move": "fly", "hover": 0.9, "speed": 1.6, "px": 0.07, "h": 1.3, "r": 0.4, "eyes": Color(0.7, 1, 1),
		"attacks": [{"kind": "pulse", "radius": 2.3}]},
	"anchor_crab": {"role": 2, "move": "side", "speed": 2.2, "px": 0.072, "h": 1.2, "r": 0.65, "eyes": Color(1, 1, 0.8), "keep": 4.0,
		"attacks": [{"kind": "lunge", "length": 6.5, "width": 1.2, "throw": true}, {"kind": "melee", "reach": 2.0, "half": 1.0, "w": 0.7}]},
	"flare": {"role": 0, "move": "fly", "hover": 0.6, "speed": 4.2, "px": 0.066, "h": 0.8, "r": 0.35, "eyes": Color(1, 1, 1),
		"attacks": [{"kind": "lunge", "length": 4.0, "width": 1.0}]},
	"coil_worm": {"role": 1, "move": "walk", "speed": 2.2, "px": 0.068, "h": 0.9, "r": 0.45, "eyes": Color(0.6, 1, 1), "keep": 5.0,
		"attacks": [{"kind": "shoot", "count": 2, "spread": 0.25, "speed": 9.0}]},
	"tokamak": {"role": 2, "move": "walk", "speed": 1.8, "px": 0.074, "h": 1.5, "r": 0.7, "eyes": Color(1, 1, 1),
		"attacks": [{"kind": "spin", "radius": 2.8}, {"kind": "shoot", "count": 5, "spread": 0.5, "speed": 6.5, "w": 0.8}]},
}


static func name_of(stage: int, role: int) -> String:
	return WorldData.PLANTS[stage]["mobs"][role]
