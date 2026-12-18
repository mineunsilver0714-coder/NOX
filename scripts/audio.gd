extends Node
## 소리 관리 (자동 로드: Audio)
## - 효과음: 여러 개를 동시에 재생하는 플레이어 묶음
## - 음악: 같은 길이의 악기 층 9개를 함께 틀어 두고, 가동한 발전소 수만큼 층을 켠다
##   (0개 = 낮은 울림과 바람뿐, 8개 = 합창까지 전부). 보스전·타이틀·최종전은 별도 곡.
## - 깊은 곳(암도가 높을수록)에서는 음악이 먹먹해진다.

const SFX := ["step", "jump", "land", "roll", "swing1", "swing2", "swing3", "spin", "charge_ready", "charging",
	"hit", "crit", "enemy_die", "parry", "hurt", "heal", "photon", "photon_big", "bank", "plant_on", "upgrade",
	"roar", "tele_white", "tele_red", "slam", "dash", "shot", "beam", "wave", "explode", "ui_move", "ui_ok",
	"ui_back", "gate", "switch", "death", "respawn", "message", "sizzle", "splash", "gust", "steam", "zap",
	"geyser", "rock", "page", "boss_down", "weak_pop", "warp", "fire", "water_rise", "blink", "mirror",
	"beam_on", "rad", "chest", "break", "coin", "heartbeat"]
const STEMS := 9
const OFF_DB := -60.0

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var pool_i := 0
var stems: Array[AudioStreamPlayer] = []
var track: AudioStreamPlayer
var track_name := ""
var layers := 0
var mode := "none"          # none / world / track
var listener := Vector3.ZERO
var music_bus := 0
var sfx_bus := 0
var lowpass: AudioEffectLowPassFilter
var _photon_chain := 0
var _photon_t := 0.0
var _fades := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_bus = _make_bus("Music")
	sfx_bus = _make_bus("SFX")
	# 버스는 default_bus_layout.tres에 미리 정의해 둔다 (웹의 샘플 재생은 실행 중에 만든 버스를 모른다)
	if AudioServer.get_bus_effect_count(music_bus) > 0 and AudioServer.get_bus_effect(music_bus, 0) is AudioEffectLowPassFilter:
		lowpass = AudioServer.get_bus_effect(music_bus, 0)
	else:
		lowpass = AudioEffectLowPassFilter.new()
		lowpass.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(music_bus, lowpass)
	for n in SFX:
		var s = load("res://audio/sfx/%s.ogg" % n)
		if s != null:
			streams[n] = s
	for i in 18:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	for i in STEMS:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		var st = load("res://audio/music/world_%d.ogg" % i)
		if st != null:
			st.loop = true
			p.stream = st
		p.volume_db = OFF_DB
		add_child(p)
		stems.append(p)
	track = AudioStreamPlayer.new()
	track.bus = "Music"
	track.volume_db = OFF_DB
	add_child(track)
	apply_volumes()


func _make_bus(bus_name: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _process(delta: float) -> void:
	_photon_t -= delta
	if _photon_t <= 0.0:
		_photon_chain = 0


func apply_volumes() -> void:
	var s: Dictionary = Game.settings
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(s.get("vol_master", 0.9)), 0.0001)))
	AudioServer.set_bus_volume_db(music_bus, linear_to_db(maxf(float(s.get("vol_music", 0.8)), 0.0001)))
	AudioServer.set_bus_volume_db(sfx_bus, linear_to_db(maxf(float(s.get("vol_sfx", 0.9)), 0.0001)))


# ---------------------------------------------------------------- 효과음

func play(sound: String, vol_db := 0.0, pitch := 1.0, rand := 0.06) -> void:
	if not streams.has(sound):
		return
	var p := pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = streams[sound]
	p.volume_db = vol_db
	p.pitch_scale = maxf(0.05, pitch * (1.0 + randf_range(-rand, rand)))
	p.play()


## 주인공에게서 멀수록 작게 들린다.
func play_at(sound: String, pos: Vector3, vol_db := 0.0, pitch := 1.0) -> void:
	var d := pos.distance_to(listener)
	if d > 30.0:
		return
	play(sound, vol_db - maxf(0.0, d - 3.0) * 0.9, pitch)


## 광자를 연달아 주우면 음이 점점 올라간다.
func photon(value: int) -> void:
	_photon_chain = mini(_photon_chain + 1, 12)
	_photon_t = 0.9
	var semis := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28]
	var p := pow(2.0, semis[_photon_chain] / 12.0)
	play("photon_big" if value >= 4 else "photon", -4.0, p, 0.0)


# ---------------------------------------------------------------- 음악

func start_world(layer_count: int) -> void:
	if track.playing:
		_fade(track, OFF_DB, 1.0)
	if mode != "world":
		mode = "world"
		var any_playing := false
		for p in stems:
			any_playing = any_playing or p.playing
		if not any_playing:
			for p in stems:
				p.play()
	set_layers(layer_count, 2.0)


func set_layers(n: int, time := 3.0) -> void:
	layers = n
	if mode != "world":
		return
	for i in STEMS:
		_fade(stems[i], 0.0 if i <= n else OFF_DB, time)


func play_track(name: String, fade := 1.2) -> void:
	mode = "track"
	for p in stems:
		_fade(p, OFF_DB, fade)
	if track_name != name or not track.playing:
		var st = load("res://audio/music/%s.ogg" % name)
		if st == null:
			return
		st.loop = true
		track.stream = st
		track.volume_db = OFF_DB
		track.play()
		track_name = name
	_fade(track, 0.0, fade)


func silence(fade := 1.5) -> void:
	mode = "none"
	for p in stems:
		_fade(p, OFF_DB, fade)
	_fade(track, OFF_DB, fade)


## 0 = 맑게, 1 = 아주 먹먹하게 (깊은 곳)
func set_muffle(v: float) -> void:
	lowpass.cutoff_hz = lerpf(20000.0, 700.0, clampf(v, 0.0, 1.0))


func _fade(p: AudioStreamPlayer, db: float, time: float) -> void:
	if _fades.has(p) and _fades[p] != null and _fades[p].is_valid():
		_fades[p].kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", db, time)
	_fades[p] = tw
