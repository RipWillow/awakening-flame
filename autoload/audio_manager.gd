extends Node
## Milestone H Open-World Audio & SFX Autoload Controller (Godot 4.8).
##
## Register as Autoload "AudioManager" in project.godot.
## Reads res://audio/audio_manifest.json to drive:
## - Programmatic AudioBus layout (Master + Limiter -> Ambient, SFX_World3D, SFX_Player, UI)
## - 5-region biome ambient beds with equal-power ping-pong crossfades + 8 m hysteresis
## - Lookout Peak elevation wind layer (y = 22..50 m)
## - River/lake proximity stream layer (Ch 1 polyline, NE/SW lakes, east crossing)
## - 3D positional emitters (lookout beacon, monastery braziers)
## - Surface-aware footsteps (ash_dirt / stone / water) with anti-repeat round-robin
## - Combat, magic, and UI one-shots with Note 10+ polyphony cap (<= 24 voices)
## - Safe complete no-op under --headless or when AudioServer has 0 buses.

const DEFAULT_MANIFEST_PATH := "res://audio/audio_manifest.json"
const DEFAULT_AUDIO_ROOT := "res://audio/"

const BUS_MASTER := "Master"
const BUS_AMBIENT := "Ambient"
const BUS_WORLD3D := "SFX_World3D"
const BUS_PLAYER := "SFX_Player"
const BUS_UI := "UI"

## The procedural noise ambient beds (region wind/marsh/hum beds, lookout wind layer,
## river/lake proximity layer) sounded like loud static on phones, so they are off and
## replaced by placeholder music from the MusicPlayer autoload. Set true to restore them.
const WORLD_AMBIENT_BEDS_ENABLED := false

# Voice priority tiers (higher = harder to steal)
const PRIO_AMBIENT := 10
const PRIO_WORLD3D := 20
const PRIO_FOOTSTEP := 30
const PRIO_COMBAT := 50
const PRIO_MAGIC := 60
const PRIO_UI := 100

var _enabled: bool = false
var _manifest: Dictionary = {}
var _clips: Dictionary = {}          # clip_id -> Dictionary
var _stream_cache: Dictionary = {}   # clip_id -> AudioStream
var _region_cfg: Dictionary = {}     # region_id -> Dictionary

# Target references (set by chapter script)
var _player: Node3D = null
var _terrain: TerrainField = null
var _world_streamer: Node = null

# Polyphony & limits
var _max_total_voices: int = 24
var _per_clip_max: int = 3

# Ambient ping-pong beds + proximity & elevation wind layers
var _bed_players: Array[AudioStreamPlayer] = []
var _active_bed_idx: int = 0
var _current_region_id: String = "inner_valley"
var _current_bed_clip: String = ""
var _crossfade_t: float = 1.0
var _crossfade_dur: float = 3.0
var _bed_from_db: float = -8.0
var _bed_to_db: float = -8.0
var _region_hysteresis_m: float = 8.0
var _last_region_change_pos: Vector2 = Vector2.ZERO

var _wind_player: AudioStreamPlayer = null
var _wind_start_y: float = 22.0
var _wind_full_y: float = 50.0
var _wind_max_db: float = -6.0
var _lookout_center: Vector2 = TerrainField.LOOKOUT_CENTER

var _stream_player: AudioStreamPlayer = null
var _stream_polyline: Array[Vector2] = []
var _ne_lake_center: Vector2 = TerrainField.EAST_LAKE_CENTER
var _ne_lake_r: float = TerrainField.EAST_LAKE_R
var _sw_lake_center: Vector2 = TerrainField.WEST_LAKE_CENTER
var _sw_lake_r: float = TerrainField.WEST_LAKE_R
var _east_crossing_xz: Vector2 = Vector2(445.0, -85.0)

# Ambient ducking state
var _ambient_base_db: float = -4.0
var _duck_current_db: float = 0.0
var _duck_target_db: float = 0.0
var _duck_release_rate: float = 8.0

# Footsteps
var _water_y: float = TerrainField.WATER_Y
var _step_groups: Dictionary = {}
var _step_last_idx: Dictionary = {}
var _step_pitch_jitter: float = 0.06
var _step_vol_jitter_db: float = 1.5
var _rng := RandomNumberGenerator.new()

# One-shot voice pool
# Each entry: { "player": AudioStreamPlayer, "clip_id": String, "priority": int, "started_ms": int }
var _voice_pool: Array[Dictionary] = []
var _world_emitters: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	_rng.randomize()
	if _is_headless():
		_enabled = false
		set_process(false)
		return
	if not _load_manifest():
		_enabled = false
		set_process(false)
		return
	_setup_audio_buses()
	_setup_ambient_players()
	_setup_voice_pool()
	_enabled = true
	set_process(true)


func _is_headless() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if OS.get_cmdline_args().has("--headless") or OS.get_cmdline_user_args().has("--headless"):
		return true
	if AudioServer.get_bus_count() == 0:
		return true
	return false


func _load_manifest() -> bool:
	if not FileAccess.file_exists(DEFAULT_MANIFEST_PATH):
		push_warning("AudioManager: manifest not found at %s" % DEFAULT_MANIFEST_PATH)
		return false
	var txt := FileAccess.get_file_as_string(DEFAULT_MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_warning("AudioManager: invalid JSON in %s" % DEFAULT_MANIFEST_PATH)
		return false
	_manifest = parsed as Dictionary

	var vl: Dictionary = _manifest.get("voice_limits", {})
	_max_total_voices = int(vl.get("total_max_voices_note10", 24))
	_per_clip_max = int(vl.get("per_clip_max_instances", 3))

	_clips.clear()
	for c_v in _manifest.get("clips", []):
		if c_v is Dictionary:
			var c: Dictionary = c_v
			_clips[str(c.get("id", ""))] = c

	_region_cfg.clear()
	for r_v in _manifest.get("regions", []):
		if r_v is Dictionary:
			var r: Dictionary = r_v
			_region_cfg[str(r.get("id", ""))] = r

	var cf: Dictionary = _manifest.get("crossfade", {})
	_region_hysteresis_m = float(cf.get("region_hysteresis_m", 8.0))
	_crossfade_dur = float(cf.get("min_duration_s", 2.5))
	var lp: Dictionary = cf.get("lookout_peak", {})
	var lc_arr: Array = lp.get("center_xz", [110.0, -75.0])
	if lc_arr.size() >= 2:
		_lookout_center = Vector2(float(lc_arr[0]), float(lc_arr[1]))
	_wind_start_y = float(lp.get("wind_blend_start_y_m", 22.0))
	_wind_full_y = float(lp.get("wind_blend_full_y_m", 50.0))
	_wind_max_db = float(lp.get("wind_layer_max_gain_db", -6.0))

	var fs: Dictionary = _manifest.get("footsteps", {})
	_water_y = float(fs.get("water_y", TerrainField.WATER_Y))
	_step_pitch_jitter = float(fs.get("pitch_jitter", 0.06))
	_step_vol_jitter_db = float(fs.get("volume_jitter_db", 1.5))
	_step_groups = fs.get("groups", {})

	_parse_emitter_geometry()
	return true


func _parse_emitter_geometry() -> void:
	_stream_polyline.clear()
	for em_v in _manifest.get("emitters", []):
		if not (em_v is Dictionary):
			continue
		var em: Dictionary = em_v
		var eid := str(em.get("id", ""))
		if eid == "chapter1_stream":
			for pt_v in em.get("polyline_xz", []):
				if pt_v is Array and (pt_v as Array).size() >= 2:
					_stream_polyline.append(Vector2(float(pt_v[0]), float(pt_v[1])))
		elif eid == "ne_twilight_lake":
			var c: Array = em.get("center_xz", [260.0, -290.0])
			if c.size() >= 2:
				_ne_lake_center = Vector2(float(c[0]), float(c[1]))
			_ne_lake_r = float(em.get("radius_m", 92.0))
		elif eid == "sw_twilight_lake":
			var c: Array = em.get("center_xz", [-290.0, 120.0])
			if c.size() >= 2:
				_sw_lake_center = Vector2(float(c[0]), float(c[1]))
			_sw_lake_r = float(em.get("radius_m", 72.0))
		elif eid == "east_river_crossing":
			var c: Array = em.get("position_xz", [445.0, -85.0])
			if c.size() >= 2:
				_east_crossing_xz = Vector2(float(c[0]), float(c[1]))


func _setup_audio_buses() -> void:
	# Ensure Master has a -1.0 dB limiter
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		var has_limiter := false
		for ei in AudioServer.get_bus_effect_count(master_idx):
			if AudioServer.get_bus_effect(master_idx, ei) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var lim := AudioEffectLimiter.new()
			lim.ceiling_db = -1.0
			lim.threshold_db = -2.0
			AudioServer.add_bus_effect(master_idx, lim)

	for b_v in _manifest.get("buses", []):
		if not (b_v is Dictionary):
			continue
		var b: Dictionary = b_v
		var bname := str(b.get("name", ""))
		if bname.is_empty() or bname == BUS_MASTER:
			continue
		var idx := AudioServer.get_bus_index(bname)
		if idx < 0:
			AudioServer.add_bus()
			idx = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, str(b.get("send", BUS_MASTER)))
		var vol_db := float(b.get("volume_db", 0.0))
		AudioServer.set_bus_volume_db(idx, vol_db)
		if bname == BUS_AMBIENT:
			_ambient_base_db = vol_db
	if not WORLD_AMBIENT_BEDS_ENABLED:
		var amb_idx := AudioServer.get_bus_index(BUS_AMBIENT)
		if amb_idx >= 0:
			AudioServer.set_bus_mute(amb_idx, true)


func _setup_ambient_players() -> void:
	_bed_players.clear()
	if not WORLD_AMBIENT_BEDS_ENABLED:
		return
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "AmbientBed_%d" % i
		p.bus = BUS_AMBIENT
		p.volume_db = -80.0
		add_child(p)
		_bed_players.append(p)

	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "LookoutWindLayer"
	_wind_player.bus = BUS_AMBIENT
	_wind_player.volume_db = -80.0
	var cf: Dictionary = _manifest.get("crossfade", {})
	var lp: Dictionary = cf.get("lookout_peak", {})
	_wind_player.pitch_scale = float(lp.get("wind_layer_pitch_scale", 1.06))
	var wind_clip := str(lp.get("wind_layer_clip", "amb_ashwood_twilight"))
	var wind_stream := _get_stream(wind_clip)
	if wind_stream != null:
		_wind_player.stream = wind_stream
	add_child(_wind_player)

	_stream_player = AudioStreamPlayer.new()
	_stream_player.name = "RiverStreamProximity"
	_stream_player.bus = BUS_AMBIENT
	_stream_player.volume_db = -80.0
	var river_stream := _get_stream("amb_river_stream")
	if river_stream != null:
		_stream_player.stream = river_stream
	add_child(_stream_player)


func _setup_voice_pool() -> void:
	_voice_pool.clear()
	var pool_size := maxi(8, _max_total_voices - 6) # reserve ~6 voices for ambient beds & 3D emitters
	for i in pool_size:
		var p := AudioStreamPlayer.new()
		p.name = "SFXVoice_%d" % i
		p.bus = BUS_PLAYER
		add_child(p)
		_voice_pool.append({
			"player": p,
			"clip_id": "",
			"priority": 0,
			"started_ms": 0,
		})


## Bind the active Player, TerrainField, and optional WorldStreamer when a chapter loads.
func bind_world(player_node: Node3D, terrain_field: TerrainField, streamer: Node = null) -> void:
	_player = player_node
	_terrain = terrain_field
	_world_streamer = streamer
	if not _enabled:
		return
	_clear_world_emitters()
	_spawn_manifest_emitters()
	if _player != null:
		_last_region_change_pos = Vector2(_player.global_position.x, _player.global_position.z)
		_start_region_bed(_query_region_id(_player.global_position), true)


func _clear_world_emitters() -> void:
	for em in _world_emitters:
		if is_instance_valid(em):
			em.queue_free()
	_world_emitters.clear()


func _spawn_manifest_emitters() -> void:
	for em_v in _manifest.get("emitters", []):
		if not (em_v is Dictionary):
			continue
		var em: Dictionary = em_v
		var clip_id := str(em.get("clip", ""))
		if clip_id != "emit_lookout_beacon" and clip_id != "emit_brazier_flame":
			continue
		if not em.has("position"):
			continue
		var pos_arr: Array = em.get("position", [])
		if pos_arr.size() < 3:
			continue
		var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		var p3d := _create_3d_emitter(clip_id, str(em.get("id", clip_id)), float(em.get("volume_db_offset", 0.0)))
		if p3d != null:
			p3d.position = pos
			add_child(p3d)
			p3d.play()
			_world_emitters.append(p3d)


## Attach a positional 3D brazier flame loop to a spawned brazier Node3D.
func attach_brazier_emitter(parent: Node3D) -> AudioStreamPlayer3D:
	if not _enabled or parent == null:
		return null
	var p3d := _create_3d_emitter("emit_brazier_flame", "BrazierFlame3D", 0.0)
	if p3d != null:
		p3d.position = Vector3(0.0, 1.1, 0.0)
		parent.add_child(p3d)
		p3d.play()
		_world_emitters.append(p3d)
	return p3d


func _create_3d_emitter(clip_id: String, node_name: String, vol_offset_db: float) -> AudioStreamPlayer3D:
	var stream := _get_stream(clip_id)
	if stream == null:
		return null
	var cfg: Dictionary = _clips.get(clip_id, {})
	var atten: Dictionary = cfg.get("attenuation_3d", {})
	var p3d := AudioStreamPlayer3D.new()
	p3d.name = node_name
	p3d.bus = BUS_WORLD3D
	p3d.stream = stream
	p3d.volume_db = float(cfg.get("default_volume_db", -6.0)) + vol_offset_db
	p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p3d.unit_size = float(atten.get("unit_size", 6.0))
	p3d.max_distance = float(atten.get("max_distance_m", 45.0))
	p3d.max_db = float(atten.get("max_db", 3.0))
	p3d.attenuation_filter_cutoff_hz = float(atten.get("attenuation_filter_cutoff_hz", 5000.0))
	p3d.attenuation_filter_db = float(atten.get("attenuation_filter_db", -12.0))
	p3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	return p3d


func _process(delta: float) -> void:
	if not _enabled:
		return
	_tick_ducking(delta)
	_tick_bed_crossfade(delta)
	if _player == null or not is_instance_valid(_player):
		return
	var ppos := _player.global_position
	var p2 := Vector2(ppos.x, ppos.z)

	# Region check with 8 m hysteresis
	var want_region := _query_region_id(ppos)
	if want_region != _current_region_id and p2.distance_to(_last_region_change_pos) >= _region_hysteresis_m:
		_last_region_change_pos = p2
		_start_region_bed(want_region, false)

	_tick_lookout_wind(ppos)
	_tick_water_proximity(p2)


func _query_region_id(ppos: Vector3) -> String:
	if _world_streamer != null and is_instance_valid(_world_streamer) and _world_streamer.has_method("get_current_region_id"):
		return str(_world_streamer.call("get_current_region_id"))
	# Fallback coarse region check matching world_layout_1500m.json
	var wx := ppos.x
	var wz := ppos.z
	if wx >= -190.0 and wx <= 220.0 and wz >= -250.0 and wz <= 160.0:
		return "inner_valley"
	if wz < -250.0 and (wx <= 190.0 or wz < -560.0):
		return "north_ashwood_ridge"
	if wx > 190.0 and wz <= 160.0:
		return "east_river_marsh_ruins"
	if wz > 160.0 and wx >= -200.0:
		return "south_monastery_sanctum"
	return "west_gearhollow_outskirts"


func _start_region_bed(region_id: String, instant: bool) -> void:
	if not WORLD_AMBIENT_BEDS_ENABLED or _bed_players.size() < 2:
		_current_region_id = region_id
		return
	_current_region_id = region_id
	var rcfg: Dictionary = _region_cfg.get(region_id, {})
	var clip_id := str(rcfg.get("bed", "amb_ashwood_twilight"))
	var target_db := float(rcfg.get("bed_volume_db", -8.0))
	if clip_id == _current_bed_clip and _bed_players[_active_bed_idx].playing:
		_bed_to_db = target_db
		if instant:
			_bed_players[_active_bed_idx].volume_db = target_db
		return
	var stream := _get_stream(clip_id)
	if stream == null:
		return
	var next_idx := 1 - _active_bed_idx
	var next_p := _bed_players[next_idx]
	next_p.stream = stream
	_bed_from_db = _bed_players[_active_bed_idx].volume_db
	_bed_to_db = target_db
	_current_bed_clip = clip_id
	if instant:
		_bed_players[_active_bed_idx].stop()
		next_p.volume_db = target_db
		next_p.play()
		_active_bed_idx = next_idx
		_crossfade_t = 1.0
	else:
		next_p.volume_db = -80.0
		next_p.play()
		_active_bed_idx = next_idx
		_crossfade_t = 0.0


func _tick_bed_crossfade(delta: float) -> void:
	if _bed_players.size() < 2:
		return
	if _crossfade_t >= 1.0:
		return
	_crossfade_t = minf(1.0, _crossfade_t + delta / maxf(0.1, _crossfade_dur))
	var cur_p := _bed_players[_active_bed_idx]
	var prev_p := _bed_players[1 - _active_bed_idx]
	# Equal-power crossfade
	var gain_in := sin(_crossfade_t * PI * 0.5)
	var gain_out := cos(_crossfade_t * PI * 0.5)
	cur_p.volume_db = _bed_to_db + linear_to_db(maxf(0.0001, gain_in))
	prev_p.volume_db = _bed_from_db + linear_to_db(maxf(0.0001, gain_out))
	if _crossfade_t >= 1.0:
		prev_p.stop()
		cur_p.volume_db = _bed_to_db


func _tick_lookout_wind(ppos: Vector3) -> void:
	if _wind_player == null or _wind_player.stream == null:
		return
	var dist := Vector2(ppos.x, ppos.z).distance_to(_lookout_center)
	var elev_t := clampf((ppos.y - _wind_start_y) / maxf(1.0, _wind_full_y - _wind_start_y), 0.0, 1.0)
	var radial_t := clampf(1.0 - maxf(0.0, dist - 70.0) / 50.0, 0.0, 1.0)
	var w := elev_t * radial_t
	if w > 0.01:
		if not _wind_player.playing:
			_wind_player.play()
		_wind_player.volume_db = _wind_max_db + linear_to_db(w)
	elif _wind_player.playing:
		_wind_player.stop()


func _tick_water_proximity(p2: Vector2) -> void:
	if _stream_player == null or _stream_player.stream == null:
		return
	var best_w := 0.0
	if not _stream_polyline.is_empty():
		var d_stream := _dist_to_polyline_2d(p2, _stream_polyline)
		best_w = maxf(best_w, 1.0 - clampf((d_stream - 6.0) / 34.0, 0.0, 1.0))
	var d_ne := maxf(0.0, p2.distance_to(_ne_lake_center) - _ne_lake_r)
	best_w = maxf(best_w, 1.0 - clampf((d_ne - 12.0) / 58.0, 0.0, 1.0))
	var d_sw := maxf(0.0, p2.distance_to(_sw_lake_center) - _sw_lake_r)
	best_w = maxf(best_w, (1.0 - clampf((d_sw - 10.0) / 50.0, 0.0, 1.0)) * 0.63)
	var d_east := p2.distance_to(_east_crossing_xz)
	best_w = maxf(best_w, 1.0 - clampf((d_east - 12.0) / 58.0, 0.0, 1.0))

	if best_w > 0.01:
		if not _stream_player.playing:
			_stream_player.play()
		_stream_player.volume_db = -7.0 + linear_to_db(best_w)
	elif _stream_player.playing:
		_stream_player.stop()


# ---------- Gameplay One-Shot Public API ----------
func play_footstep(world_pos: Vector3, surface_override: String = "") -> void:
	if not _enabled:
		return
	var surf := surface_override
	if surf.is_empty():
		surf = detect_surface(world_pos)
	if surf == "swim":
		return
	var group: Array = _step_groups.get(surf, _step_groups.get("ash_dirt", []))
	if group.is_empty():
		return
	var last := int(_step_last_idx.get(surf, -1))
	var idx := _rng.randi_range(0, group.size() - 1)
	if group.size() > 1 and idx == last:
		idx = (idx + 1) % group.size()
	_step_last_idx[surf] = idx
	var clip_id := str(group[idx])
	var vol_jit := _rng.randf_range(-_step_vol_jitter_db, _step_vol_jitter_db)
	_play_oneshot(clip_id, BUS_PLAYER, PRIO_FOOTSTEP, vol_jit, _step_pitch_jitter)


func detect_surface(world_pos: Vector3) -> String:
	var gy := _terrain.height_at(world_pos.x, world_pos.z) if _terrain != null else world_pos.y
	if gy <= _water_y + 0.05:
		if gy >= _water_y - 0.6:
			return "water"
		return "swim"
	# Stone detection: Lookout terrace, steep rocky slopes, or monastery courtyard
	if Vector2(world_pos.x, world_pos.z).distance_to(_lookout_center) <= 13.0 and world_pos.y >= 49.0:
		return "stone"
	if _terrain != null:
		var n := _terrain.normal_at(world_pos.x, world_pos.z)
		if rad_to_deg(acos(clampf(n.y, -1.0, 1.0))) >= 24.0:
			return "stone"
	return "ash_dirt"


## Combat one-shots: "sword_slash", "sword_impact", "jump", "land", "dodge"
func play_combat(id: String) -> void:
	if not _enabled:
		return
	var clip_id := id if id.begins_with("sfx_") else ("sfx_" + id)
	_play_oneshot(clip_id, BUS_PLAYER, PRIO_COMBAT, 0.0, -1.0)
	if clip_id == "sfx_sword_impact":
		duck_ambient(-3.0, 0.4)


## Magic one-shots: "flame_cast", "flame_whoosh"
func play_magic(id: String) -> void:
	if not _enabled:
		return
	var clip_id := id if id.begins_with("sfx_") else ("sfx_" + id)
	_play_oneshot(clip_id, BUS_PLAYER, PRIO_MAGIC, 0.0, -1.0)
	if clip_id == "sfx_flame_cast":
		duck_ambient(-3.0, 0.4)


## UI one-shots: "click", "toast_chime"
func play_ui(id: String) -> void:
	if not _enabled:
		return
	var clip_id := id if id.begins_with("ui_") else ("ui_" + id)
	_play_oneshot(clip_id, BUS_UI, PRIO_UI, 0.0, 0.0)
	if clip_id == "ui_toast_chime":
		duck_ambient(-2.0, 0.8)


func duck_ambient(duck_db: float, release_s: float = 0.5) -> void:
	if not _enabled:
		return
	_duck_target_db = minf(_duck_target_db, duck_db)
	_duck_current_db = minf(_duck_current_db, duck_db)
	_duck_release_rate = absf(duck_db) / maxf(0.05, release_s)


func _tick_ducking(delta: float) -> void:
	if _duck_current_db < -0.01:
		_duck_current_db = minf(0.0, _duck_current_db + _duck_release_rate * delta)
		_duck_target_db = _duck_current_db
		var idx := AudioServer.get_bus_index(BUS_AMBIENT)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, _ambient_base_db + _duck_current_db)


func _play_oneshot(clip_id: String, bus_name: String, priority: int, vol_offset_db: float, pitch_jitter_override: float) -> void:
	var stream := _get_stream(clip_id)
	if stream == null:
		return
	var cfg: Dictionary = _clips.get(clip_id, {})
	var jitter := pitch_jitter_override if pitch_jitter_override >= 0.0 else float(cfg.get("pitch_jitter", 0.0))

	# Enforce per-clip max instances
	var same_count := 0
	var oldest_same: Dictionary = {}
	for v in _voice_pool:
		var p: AudioStreamPlayer = v["player"]
		if p.playing and str(v["clip_id"]) == clip_id:
			same_count += 1
			if oldest_same.is_empty() or int(v["started_ms"]) < int(oldest_same["started_ms"]):
				oldest_same = v

	var slot: Dictionary = {}
	if same_count >= _per_clip_max and not oldest_same.is_empty():
		slot = oldest_same
	else:
		# Find a free voice
		for v in _voice_pool:
			if not (v["player"] as AudioStreamPlayer).playing:
				slot = v
				break
		# Priority voice stealing (never steal UI)
		if slot.is_empty():
			var victim: Dictionary = {}
			for v in _voice_pool:
				var vprio := int(v["priority"])
				if vprio >= PRIO_UI or vprio > priority:
					continue
				if victim.is_empty() or vprio < int(victim["priority"]) 						or (vprio == int(victim["priority"]) and int(v["started_ms"]) < int(victim["started_ms"])):
					victim = v
			if victim.is_empty():
				return
			slot = victim

	var player: AudioStreamPlayer = slot["player"]
	player.stop()
	player.bus = bus_name
	player.stream = stream
	player.volume_db = float(cfg.get("default_volume_db", -6.0)) + vol_offset_db
	player.pitch_scale = 1.0 + (_rng.randf_range(-jitter, jitter) if jitter > 0.0 else 0.0)
	player.play()
	slot["clip_id"] = clip_id
	slot["priority"] = priority
	slot["started_ms"] = Time.get_ticks_msec()


func _get_stream(clip_id: String) -> AudioStream:
	if _stream_cache.has(clip_id):
		return _stream_cache[clip_id] as AudioStream
	if not _clips.has(clip_id):
		return null
	var cfg: Dictionary = _clips[clip_id]
	var rel := str(cfg.get("path", ""))
	if rel.is_empty():
		return null
	var full_path := DEFAULT_AUDIO_ROOT + rel
	if not ResourceLoader.exists(full_path):
		return null
	var res := ResourceLoader.load(full_path)
	if res is AudioStream:
		if res is AudioStreamOggVorbis:
			(res as AudioStreamOggVorbis).loop = bool(cfg.get("loop", false))
		_stream_cache[clip_id] = res
		return res as AudioStream
	return null


static func _dist_to_polyline_2d(p: Vector2, pts: Array[Vector2]) -> float:
	var best := 1e9
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0) if len2 > 0.0001 else 0.0
		best = minf(best, p.distance_to(a + ab * t))
	return best
