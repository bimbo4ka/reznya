extends Node

const SAMPLE_RATE := 22050

var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _current_track: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_sfx_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -10.0
	add_child(_music_player)

	_build_sfx()
	_build_music_loops()

func _build_sfx() -> void:
	_sfx_streams["pistol"] = _make_gunshot(0.16, 480.0, 90.0, 0.85)
	_sfx_streams["shotgun"] = _make_gunshot(0.28, 300.0, 55.0, 1.0)
	_sfx_streams["smg"] = _make_gunshot(0.09, 620.0, 140.0, 0.65)
	_sfx_streams["melee_swing"] = _make_whoosh(0.11, 420.0, 140.0)
	_sfx_streams["melee_hit"] = _make_impact(0.14, 150.0, 50.0, 0.9)
	_sfx_streams["execute"] = _make_impact(0.22, 120.0, 38.0, 1.0)
	_sfx_streams["door_kick"] = _make_impact(0.15, 190.0, 65.0, 0.8)
	_sfx_streams["pickup"] = _make_tone(0.07, 520.0, 780.0, 0.35)
	_sfx_streams["throw"] = _make_whoosh(0.09, 600.0, 240.0)
	_sfx_streams["empty"] = _make_tone(0.05, 220.0, 140.0, 0.3)
	_sfx_streams["alert"] = _make_tone(0.12, 740.0, 920.0, 0.35)
	_sfx_streams["clue"] = _make_chime(0.32, [440.0, 554.37, 659.25])
	_sfx_streams["player_death"] = _make_gunshot(0.35, 240.0, 45.0, 0.95)
	_sfx_streams["stage_clear"] = _make_tone(0.25, 320.0, 160.0, 0.3)
	_sfx_streams["ui_blip"] = _make_tone(0.04, 680.0, 720.0, 0.22)
	_sfx_streams["glass_break"] = _make_glass_shatter(0.28)

func _build_music_loops() -> void:
	# Three short pulsing synthwave loops (4 bars / ~3.6-4.0s seamless loop)
	_music_streams["pink_step"] = _make_synth_loop(124.0, [110.0, 110.0, 130.81, 146.83, 110.0, 110.0, 164.81, 146.83], true)
	_music_streams["afterglow"] = _make_synth_loop(132.0, [98.0, 98.0, 116.54, 130.81, 98.0, 146.83, 130.81, 116.54], true)
	_music_streams["starlight"] = _make_synth_loop(118.0, [82.41, 82.41, 98.0, 82.41, 110.0, 98.0, 73.42, 82.41], false)

func play_sfx(sfx_name: String, pitch_jitter: float = 0.08, volume_offset_db: float = 0.0) -> void:
	if not _sfx_streams.has(sfx_name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sfx_streams[sfx_name]
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.volume_db = -4.0 + volume_offset_db
			p.play()
			return
	# Fallback if all busy
	_sfx_players[0].stream = _sfx_streams[sfx_name]
	_sfx_players[0].pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	_sfx_players[0].volume_db = -4.0 + volume_offset_db
	_sfx_players[0].play()

func play_music(track_id: String) -> void:
	if track_id == "":
		stop_music()
		return
	if _current_track == track_id and _music_player.playing:
		return
	if not _music_streams.has(track_id):
		return
	_current_track = track_id
	_music_player.stream = _music_streams[track_id]
	_music_player.volume_db = -10.0
	_music_player.play()

func stop_music() -> void:
	_current_track = ""
	_music_player.stop()

func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		var s := int(round(v * 32767.0))
		bytes.encode_s16(i * 2, s)
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _make_gunshot(dur: float, f_start: float, f_end: float, punch: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 2.2)
		var freq := lerpf(f_start, f_end, pow(t, 0.35))
		phase += TAU * freq / SAMPLE_RATE
		var body := sin(phase) * exp(-t * 14.0) * punch
		var noise := randf_range(-1.0, 1.0) * env * 0.75
		samples[i] = clampf((body + noise) * 0.85, -1.0, 1.0)
	return _pack_wav(samples)

func _make_impact(dur: float, f_start: float, f_end: float, punch: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 2.6)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / SAMPLE_RATE
		var thud := sin(phase) * punch * env
		var crunch := randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.45
		samples[i] = clampf(thud + crunch, -1.0, 1.0)
	return _pack_wav(samples)

func _make_whoosh(dur: float, f_start: float, f_end: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var last := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var env := sin(t * PI)
		var cutoff := lerpf(f_start, f_end, t) / float(SAMPLE_RATE)
		var n := randf_range(-1.0, 1.0)
		last = lerpf(last, n, clampf(cutoff * 12.0, 0.02, 0.9))
		samples[i] = last * env * 0.55
	return _pack_wav(samples)

func _make_tone(dur: float, f_start: float, f_end: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var env := (1.0 - t) * minf(t * 20.0, 1.0)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / SAMPLE_RATE
		samples[i] = sin(phase) * env * amp
	return _pack_wav(samples)

func _make_chime(dur: float, freqs: Array) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var seg: int = maxi(1, count / maxi(1, freqs.size()))
	var phase := 0.0
	for i in range(count):
		var idx: int = mini(i / seg, freqs.size() - 1)
		var local_t := float(i % seg) / float(seg)
		var freq: float = freqs[idx]
		phase += TAU * freq / SAMPLE_RATE
		var env := pow(1.0 - local_t, 1.5)
		samples[i] = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.2) * env * 0.45
	return _pack_wav(samples)

func _make_glass_shatter(dur: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		p1 += TAU * 2350.0 / SAMPLE_RATE
		p2 += TAU * 3420.0 / SAMPLE_RATE
		p3 += TAU * 4890.0 / SAMPLE_RATE
		var ring := (sin(p1) * 0.35 + sin(p2) * 0.3 + sin(p3) * 0.25) * exp(-t * 9.0)
		var burst := randf_range(-1.0, 1.0) * exp(-t * 14.0) * 0.75
		samples[i] = clampf((ring + burst) * 0.8, -1.0, 1.0)
	return _pack_wav(samples)

func _make_synth_loop(bpm: float, bass_notes: Array, bright_lead: bool) -> AudioStreamWAV:
	var beat_dur := 60.0 / bpm
	var sixteenth := beat_dur / 4.0
	var total_steps := bass_notes.size() * 2 # 16 sixteenth steps = 1 bar or 2 bars
	var total_dur := total_steps * sixteenth
	var count := int(total_dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)

	var bass_phase := 0.0
	var kick_phase := 0.0
	var lead_phase := 0.0

	for i in range(count):
		var sec := float(i) / float(SAMPLE_RATE)
		var step_f := sec / sixteenth
		var step_idx := int(step_f) % total_steps
		var step_t: float = step_f - floorf(step_f)

		# Driving synthwave bass on every 16th note
		var note_freq: float = bass_notes[(step_idx / 2) % bass_notes.size()]
		bass_phase += TAU * note_freq / SAMPLE_RATE
		var saw := 2.0 * fmod(bass_phase / TAU, 1.0) - 1.0
		var bass_env := exp(-step_t * 3.8)
		var bass := (saw * 0.45 + sin(bass_phase * 0.5) * 0.55) * bass_env * 0.38

		# Four-on-the-floor kick on steps 0, 4, 8, 12
		var kick := 0.0
		if step_idx % 4 == 0:
			var kt: float = step_t
			var kf := lerpf(135.0, 46.0, pow(kt, 0.4))
			kick_phase += TAU * kf / SAMPLE_RATE
			kick = sin(kick_phase) * exp(-kt * 7.5) * 0.55
		else:
			kick_phase = 0.0

		# Snare/hat noise on 4 & 12 or offbeats
		var hat := 0.0
		if step_idx % 4 == 2:
			hat = randf_range(-1.0, 1.0) * exp(-step_t * 14.0) * 0.16
		elif step_idx % 8 == 4:
			hat = randf_range(-1.0, 1.0) * exp(-step_t * 8.0) * 0.25

		# Sparse neon arp
		var lead := 0.0
		if bright_lead and (step_idx % 2 == 1):
			var lf := note_freq * 4.0
			lead_phase += TAU * lf / SAMPLE_RATE
			lead = sin(lead_phase) * exp(-step_t * 5.0) * 0.12

		samples[i] = clampf(bass + kick + hat + lead, -0.95, 0.95)
	return _pack_wav(samples, true)
