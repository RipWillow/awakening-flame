extends Node
## MusicPlayer (autoload): placeholder background music for "Awakening of the Flame".
##
## Replaces the old procedural noise ambient beds (turned off in AudioManager via
## WORLD_AMBIENT_BEDS_ENABLED). Plays a random track from res://audio/music/, then
## another random track when it ends, never the same track twice in a row, forever.
##
## Routing: AudioStreamPlayer -> "Music" bus (created here) -> Master.
## Level: MUSIC_BUS_DB (-14 dB) scaled by the user setting
## GameState.settings["music_volume"] (0.0 .. 1.0, default 1.0), which the
## Settings menu "Music volume" slider controls.
## Safe no-op under --headless.

const MUSIC_DIR := "res://audio/music/"
const TRACKS: Array[String] = [
	"music_breves_dies_hominis.ogg",
	"music_fantasy_choir_1.ogg",
	"music_a_legend_will_rise.ogg",
	"music_treasure_hunter.ogg",
	"music_field_of_dreams.ogg",
	"music_town_theme.ogg",
	"music_old_tower_inn.ogg",
]

const BUS_MUSIC := "Music"
## Comfortable background level for the Music bus at music_volume = 1.0.
const MUSIC_BUS_DB := -14.0
const FADE_IN_S := 2.5
const CROSSFADE_S := 1.5
const SETTING_KEY := "music_volume"

## User music volume, 0.0 (silent) .. 1.0 (MUSIC_BUS_DB). Mirrors the saved setting.
var music_volume: float = 1.0

var _enabled: bool = false
var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _last_idx: int = -1
var _current_idx: int = -1
var _streams: Array[AudioStream] = []
var _rng := RandomNumberGenerator.new()
var _fade: Tween = null
var _started: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if _is_headless():
		return
	_ensure_music_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "MusicPlayer_%d" % i
		p.bus = BUS_MUSIC
		p.volume_db = -80.0
		p.finished.connect(_on_track_finished.bind(p))
		add_child(p)
		_players.append(p)
	for t in TRACKS:
		var path := MUSIC_DIR + t
		if ResourceLoader.exists(path):
			var s := ResourceLoader.load(path)
			if s is AudioStream:
				if s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = false
				_streams.append(s)
		else:
			push_warning("MusicPlayer: missing track %s" % path)
	if _streams.is_empty():
		return
	_enabled = true
	# Settings load is deferred by GameState; apply the saved volume after it.
	_apply_saved_volume.call_deferred()
	_start_first.call_deferred()


func _is_headless() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if OS.get_cmdline_args().has("--headless") or OS.get_cmdline_user_args().has("--headless"):
		return true
	return AudioServer.get_bus_count() == 0


func _ensure_music_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_MUSIC)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, BUS_MUSIC)
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, MUSIC_BUS_DB)


func _apply_saved_volume() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and "settings" in gs:
		music_volume = clampf(float(gs.settings.get(SETTING_KEY, 1.0)), 0.0, 1.0)
	_apply_bus_volume()


func _apply_bus_volume() -> void:
	var idx := AudioServer.get_bus_index(BUS_MUSIC)
	if idx < 0:
		return
	if music_volume <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, MUSIC_BUS_DB + linear_to_db(music_volume))


## Set user music volume (0.0 .. 1.0). Persisting is the caller's job (Settings menu saves it).
func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	if _enabled or AudioServer.get_bus_index(BUS_MUSIC) >= 0:
		_apply_bus_volume()


func get_music_volume() -> float:
	return music_volume


func current_track() -> String:
	if _current_idx < 0:
		return ""
	return str(_streams[_current_idx].resource_path.get_file())


func _pick_next() -> int:
	var n := _streams.size()
	if n <= 1:
		return 0
	var i := _rng.randi_range(0, n - 1)
	while i == _last_idx:
		i = _rng.randi_range(0, n - 1)
	return i


func _start_first() -> void:
	if not _enabled or _started:
		return
	_started = true
	_play_index(_pick_next(), FADE_IN_S)


func _play_index(i: int, fade_s: float) -> void:
	var prev := _players[_active]
	_active = 1 - _active if _players.size() > 1 else 0
	var p := _players[_active]
	_last_idx = i
	_current_idx = i
	p.stream = _streams[i]
	p.volume_db = -80.0
	p.play()
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.set_parallel(true)
	_fade.tween_property(p, "volume_db", 0.0, fade_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if prev != p and prev.playing:
		_fade.tween_property(prev, "volume_db", -80.0, minf(fade_s, CROSSFADE_S))
		_fade.chain().tween_callback(prev.stop)


func _on_track_finished(p: AudioStreamPlayer) -> void:
	if not _enabled:
		return
	# Ignore the player that was faded out by a manual skip.
	if p != _players[_active]:
		return
	_play_index(_pick_next(), CROSSFADE_S)


## Skip to another random track (never the current one).
func skip() -> void:
	if _enabled:
		_play_index(_pick_next(), CROSSFADE_S)
