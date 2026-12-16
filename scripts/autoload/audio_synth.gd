extends Node

const SAMPLE_RATE := 22050

var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _current_track: String = ""

# Local bus for the half-second shock. Muting and filters stay off the Master bus.
const STUDIO_BUS := &"Pink Step"
var _filter := AudioEffectLowPassFilter.new()
var _bus := -1
var _space: Array[AudioStreamPlayer2D] = []
var _room := AudioEffectReverb.new()
var _beat_player := AudioStreamPlayer.new()
var _scene_player := AudioStreamPlayer.new()
var _withdrawal := AudioStreamPlayer.new()
var _output_latency := 0.0
var _refresh_at := 0
var _heartbeat := 0.0
var _music_gain := 0.0
var _effect_gain := 0.0
var _muted_room := false

func mix_levels(music: int, effects: int) -> void:
	_music_gain = linear_to_db(maxf(0.00001,music/100.0))
	_effect_gain = linear_to_db(maxf(0.00001,effects/100.0))
	_beat_player.volume_db = -13.5+_music_gain
	_withdrawal.volume_db = -14.0+_effect_gain
	set_muffled(_muted_room)

func set_withdrawal(active: bool) -> void:
	if active and not _withdrawal.playing:
		_withdrawal.volume_db = -14.0+_effect_gain
		_withdrawal.play()
	elif not active and _withdrawal.playing:
		_withdrawal.stop()

func ambience(large: bool,rush: bool,low: bool,delta: float) -> void:
	_room.room_size = 0.65 if large else 0.31
	_room.wet = 0.092 if large else 0.038
	_heartbeat -= delta
	if low and _heartbeat<=0.0:
		_heartbeat = 0.68
		play_sfx("pulse",0.023,-7)
	if rush and _current_track=="side_a" and not _beat_player.playing:
		_beat_player.play()
	elif not rush:
		_beat_player.stop()

func spatial(id: String,pan: float,level: float) -> void:
	if id not in _sfx_streams:
		return
	var center := get_viewport().get_visible_rect().get_center()
	for player in _space:
		if not player.playing:
			player.position = center+Vector2.RIGHT*pan*center.x
			player.stream = _sfx_streams[id]
			player.volume_db = level-4.0+_effect_gain
			player.pitch_scale = randf_range(0.946,1.054)
			player.play()
			return
	play_sfx(id,0.06,level)


func shock(amount: float) -> void:
	if _bus<0:
		return
	var strength := smoothstep(0.0,0.83,amount)
	_filter.cutoff_hz = lerpf(18500.0,750.0,pow(strength,0.28))
	AudioServer.set_bus_effect_enabled(_bus,0,amount>0.0)
	AudioServer.set_bus_volume_db(_bus,-5.5*strength)

func _ready() -> void:
	_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(_bus,STUDIO_BUS)
	AudioServer.add_bus_effect(_bus,_filter)
	_room.dry = 1.0
	_room.wet = 0.0
	AudioServer.add_bus_effect(_bus,_room)
	for i in 16:
		var player := AudioStreamPlayer2D.new()
		player.bus = STUDIO_BUS
		player.max_distance = 4096
		player.panning_strength = 1.6
		add_child(player)
		_space.append(player)
	_beat_player.bus = STUDIO_BUS
	_beat_player.volume_db = -13.5
	add_child(_beat_player)
	_scene_player.bus = STUDIO_BUS
	add_child(_scene_player)
	_withdrawal.bus = STUDIO_BUS
	_withdrawal.stream = _make_withdrawal()
	add_child(_withdrawal)
	shock(0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = STUDIO_BUS
		p.volume_db = -4.0
		add_child(p)
		_sfx_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -10.0
	_music_player.bus = STUDIO_BUS
	add_child(_music_player)

	_build_sfx()
	_build_music_loops()
	_beat_player.stream = _music_streams["pink_step"]

func _build_sfx() -> void:
	_sfx_streams["crack"] = _foley(0.29,0)
	_sfx_streams["cry"] = _foley(0.32,1)
	_sfx_streams["gasp"] = _foley(0.43,2)
	_sfx_streams["memory"] = _make_chime(1.45,[329.63,493.88,659.25,622.25,493.88])
	_sfx_streams["sms"] = _make_chime(0.42,[880.0,1174.66])
	_sfx_streams["payout"] = _make_chime(0.71,[440.0,554.37,659.25,880.0,1108.7])
	_sfx_streams["tile"] = _make_impact(0.079,360.0,94.0,0.31)
	_sfx_streams["wood"] = _make_impact(0.124,209.0,59.0,0.45)
	_sfx_streams["pulse"] = _make_impact(0.34,88.0,42.0,0.78)
	_sfx_streams["thump"] = _make_impact(0.27,131.0,43.0,0.86)
	_sfx_streams["pistol"] = _make_gunshot(0.36, 420.0, 79.0, 0.89)
	_sfx_streams["shotgun"] = _make_gunshot(0.49, 280.0, 53.0, 1.0)
	_sfx_streams["smg"] = _make_gunshot(0.215, 610.0, 104.0, 0.73)
	_sfx_streams["shock"] = _make_impact(0.38,119.0,31.0,0.98)
	_sfx_streams["splash"] = _make_splash()
	_sfx_streams["melee_swing"] = _make_whoosh(0.11, 420.0, 140.0)
	_sfx_streams["katana"] = _blade_swish()
	_sfx_streams["melee_hit"] = _make_impact(0.14, 150.0, 50.0, 0.9)
	_sfx_streams["execute"] = _make_impact(0.22, 120.0, 38.0, 1.0)
	_sfx_streams["door_kick"] = _make_impact(0.15, 190.0, 65.0, 0.8)
	_sfx_streams["pickup"] = _make_tone(0.07, 520.0, 780.0, 0.35)
	_sfx_streams["throw"] = _make_whoosh(0.09, 600.0, 240.0)
	_sfx_streams["empty"] = _make_click()
	_sfx_streams["alert"] = _make_tone(0.12, 740.0, 920.0, 0.35)
	_sfx_streams["clue"] = _make_chime(0.32, [440.0, 554.37, 659.25])
	_sfx_streams["player_death"] = _make_gunshot(0.35, 240.0, 45.0, 0.95)
	_sfx_streams["stage_clear"] = _make_tone(0.25, 320.0, 160.0, 0.3)
	_sfx_streams["ui_blip"] = _make_tone(0.04, 680.0, 720.0, 0.22)
	_sfx_streams["type"] = _make_tone(0.024, 660.0, 344.0, 0.16)
	_sfx_streams["glass_break"] = _make_glass_shatter(0.28)

func _build_music_loops() -> void:
	_music_streams["side_a"] = preload("res://assets/pink_step/side_a.ogg")
	for id in ["after_hours","carbon","gilded","take_07","crown","sirens","lobby"]:
		_music_streams[id] = load("res://assets/pink_step/"+id+".ogg")
	_music_streams["apartment"] = _make_room_loop()
	# Extra percussion layer for the first chapter.
	_music_streams["pink_step"] = _make_synth_loop(124.0, [110.0, 110.0, 130.81, 146.83, 110.0, 110.0, 164.81, 146.83], true)

func _make_room_loop() -> AudioStreamWAV:
	# Low refrigerator and rain-like room tone; deliberately far below level music.
	var count := SAMPLE_RATE*4
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i)/SAMPLE_RATE
		var swell := 0.72+0.28*sin(TAU*t/4.0)
		samples[i] = (sin(TAU*48.0*t)+0.34*sin(TAU*73.0*t)+0.12*sin(TAU*119.0*t))*0.025*swell
	return _pack_wav(samples,true)

func _make_closed_club() -> AudioStreamWAV:
	# Ventilation, rain on glass and isolated drops. Keep the game RNG untouched.
	var rain := RandomNumberGenerator.new()
	rain.seed = 4197
	var samples := PackedFloat32Array()
	samples.resize(5*SAMPLE_RATE)
	var air := 0.0
	for i in samples.size():
		var t := float(i)/SAMPLE_RATE
		air = lerpf(air,rain.randf_range(-1,1),0.11)
		var hum := 0.054*sin(TAU*52*t)+0.029*sin(TAU*78*t)
		samples[i] = hum+air*(0.14+0.05*sin(TAU*t/5.0))*smoothstep(0,0.04,minf(t,5-t))
	for at in [0.27,1.08,1.26,3.54,4.31]:
		var pitch := rain.randf_range(510,870)
		for i in int(SAMPLE_RATE*0.36):
			var t := float(i)/SAMPLE_RATE
			samples[int(at*SAMPLE_RATE)+i] += 0.05*sin(TAU*(pitch+140*t)*t)*exp(-21*t)
	return _pack_wav(samples,true)

func _make_withdrawal() -> AudioStreamWAV:
	# Four subdued double beats in a seamless three-second loop. The high
	# partials beat against each other, well below the volume of the pulse.
	var samples := PackedFloat32Array()
	samples.resize(3*SAMPLE_RATE)
	for i in samples.size():
		var t := float(i)/SAMPLE_RATE
		var phase := fmod(t,0.75)
		var echo := maxf(0.0,phase-0.16)
		var thud := sin(TAU*68*phase)*exp(-phase*23.0)
		thud += 0.55*sin(TAU*76*echo)*exp(-echo*27.0)
		var ring := sin(TAU*1380*t)+0.62*sin(TAU*1382*t)
		samples[i] = thud*0.47+ring*0.017*(0.6-0.4*cos(TAU*t/3.0))
	return _pack_wav(samples,true)

func play_sfx(sfx_name: String, pitch_jitter: float = 0.08, volume_offset_db: float = 0.0) -> void:
	if not _sfx_streams.has(sfx_name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sfx_streams[sfx_name]
			p.pitch_scale = 1.0 if pitch_jitter==0 else randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.volume_db = -4.0 + volume_offset_db + _effect_gain
			p.play()
			return
	# A typewriter tick must never cut off a longer sound.
	if sfx_name=="type":
		return
	# Fallback if all busy
	_sfx_players[0].stream = _sfx_streams[sfx_name]
	_sfx_players[0].pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	_sfx_players[0].volume_db = -4.0 + volume_offset_db + _effect_gain
	_sfx_players[0].play()

# Keep the last cutscene cue out of the next screen when a page is skipped.
func scene_cue(id: String="") -> void:
	_scene_player.stop()
	if _sfx_streams.has(id):
		_scene_player.stream = _sfx_streams[id]
		_scene_player.volume_db = -9.0+_effect_gain
		_scene_player.play()

func play_music(track_id: String) -> void:
	if track_id!="apartment":
		set_withdrawal(false)
	if track_id == "":
		stop_music()
		return
	if _current_track == track_id and _music_player.playing:
		return
	if track_id=="closed_club" and track_id not in _music_streams:
		_music_streams[track_id] = _make_closed_club()
	if not _music_streams.has(track_id):
		return
	_current_track = track_id
	_music_player.stream = _music_streams[track_id]
	set_muffled(false)
	_music_player.play()

# Use the audible beat even after pausing, resizing or looping the club track.
func sync_beats(fallback: float,bpm: float) -> float:
	if not _music_player.playing or DisplayServer.get_name()=="headless" or OS.has_feature("movie"):
		return fallback
	var now := Time.get_ticks_msec()
	if now>=_refresh_at:
		_output_latency = AudioServer.get_output_latency()
		_refresh_at = now+1500
	var seconds := _music_player.get_playback_position()+AudioServer.get_time_since_last_mix()-_output_latency
	var measured := maxf(0.0,seconds*bpm/60.0)
	return fallback+wrapf(measured-fallback,-64.0,64.0)

var _room_fade: Tween

func fade_music_out(duration: float) -> void:
	if _room_fade and _room_fade.is_valid():
		_room_fade.kill()
	_room_fade = create_tween()
	_room_fade.tween_property(_music_player,"volume_db",-80.0+_music_gain,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func set_muffled(active: bool) -> void:
	_muted_room = active
	var target := (-20.0 if active else -10.0)+_music_gain
	if _room_fade and _room_fade.is_valid():
		_room_fade.kill()
	if _current_track=="apartment" and _music_player.playing:
		_room_fade = create_tween()
		_room_fade.tween_property(_music_player,"volume_db",target,0.55).set_trans(Tween.TRANS_SINE)
	else:
		_music_player.volume_db = target

func stop_music() -> void:
	set_withdrawal(false)
	_beat_player.stop()
	_room.wet = 0.0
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

func _blade_swish() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(SAMPLE_RATE*0.32))
	var noise := RandomNumberGenerator.new()
	noise.seed = 89
	var last := 0.0
	for i in samples.size():
		var t := float(i)/SAMPLE_RATE
		last = lerpf(last,noise.randf_range(-1,1),0.66)
		var air := sin(PI*minf(1,t/0.145))
		var ring := sin(TAU*t*2130)+sin(TAU*t*3280)
		samples[i] = last*air*0.64+ring*0.14*exp(-t*16)
	return _pack_wav(samples)

func _make_click() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(SAMPLE_RATE*0.095))
	var noise := RandomNumberGenerator.new()
	noise.seed = 714
	for i in samples.size():
		var t := float(i)/SAMPLE_RATE
		for delay: float in [0.0,0.023]:
			var age := t-delay
			if age < 0:
				continue
			var ring := sin(TAU*age*2140)+0.6*sin(TAU*age*3630)
			var snap := noise.randf_range(-1,1)*exp(-age*390)
			samples[i] += (0.32*ring*exp(-age*89)+snap*0.65)*(1.0 if delay else 0.52)
	return _pack_wav(samples)

func _make_gunshot(dur: float, f_start: float, f_end: float, punch: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var rumble := 0.0
	var smooth := 0.0
	var early := int(SAMPLE_RATE*0.054)
	var late := int(SAMPLE_RATE*0.091)
	for i in count:
		var t := float(i)/SAMPLE_RATE
		var u := t/dur
		var noise := randf_range(-1.0,1.0)
		smooth = lerpf(smooth,noise,0.29)
		rumble = lerpf(rumble,noise,0.064)
		phase += TAU*(f_end+(f_start-f_end)*exp(-t*102.0))/SAMPLE_RATE
		var attack := (noise-smooth)*1.46*exp(-t*116.0)
		var thud := (sin(phase)*0.87+rumble*1.6)*exp(-u*7.2)
		var air := (noise*0.29+smooth*1.53)*exp(-u*5.0)
		var room := samples[i-early]*0.28 if i>=early else 0.0
		if i>=late:
			var click := sin(t*TAU*2750.0)+sin(t*TAU*1865.0)
			room += samples[i-late]*0.16+click*0.085*exp(-float(i-late)/330.0)
		samples[i] = tanh((attack+thud+air)*1.41+room)*punch*(1.0-smoothstep(0.67,1.0,u))
	return _pack_wav(samples)

func _make_splash() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(0.24*SAMPLE_RATE))
	var wet := 0.0
	var phase := 0.0
	for i in samples.size():
		var t := float(i)/samples.size()
		wet = lerpf(wet,randf_range(-1.0,1.0),0.42)
		phase += TAU*(160.0+sin(37.0*t)*125.0)/SAMPLE_RATE
		samples[i] = (0.31*sin(phase)+wet*(0.65+0.35*cos(82.0*t)))*pow(1.0-t,2.0)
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


# Short synthetic effort sounds. A noise source excites a pair of formants.
func _foley(duration: float,kind: int) -> AudioStreamWAV:
	var count := int(duration*SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var noise := RandomNumberGenerator.new()
	noise.seed = 2309+kind
	var phase := 0.0
	var a := 0.0
	var b := 0.0
	var prev_a := 0.0
	var prev_b := 0.0
	for i in count:
		var t := float(i)/count
		var hiss := noise.randf_range(-1.0,1.0)
		var env := smoothstep(0.0,0.064,t)*pow(1.0-t,1.6)
		if kind==0:
			samples[i] = (hiss*0.74+sin(t*647.0)*0.31)*pow(1.0-fmod(t*4.0,1.0),3.3)*(1.0-t)
			continue
		var pitch := (244.0 if kind==2 else 146.0)*(1.0+0.32*sin(6.1*t)-t*0.52)
		phase = fmod(phase+pitch/SAMPLE_RATE,1.0)
		var excitation := pow(phase,7.0)+hiss*(0.027+t*0.17)
		var f1 := 570.0+sin(t*4.3)*228.0
		var next_a := excitation+1.91*cos(TAU*f1/SAMPLE_RATE)*a-0.914*prev_a
		var next_b := excitation+1.86*cos(TAU*(1370.0-t*325.0)/SAMPLE_RATE)*b-0.87*prev_b
		prev_a = a
		prev_b = b
		a = next_a
		b = next_b
		samples[i] = tanh((a*0.17+b*0.09)*env*0.87)
	return _pack_wav(samples)
