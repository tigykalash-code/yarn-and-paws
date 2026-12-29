extends Node

const RATE := 16000
const LOOP_TIME := 8.0
var effects: Dictionary = {}
var music: Dictionary = {}
var ambience: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var music_player: AudioStreamPlayer
var ambience_player: AudioStreamPlayer
var cursor := 0
var location := ""
var bird_timer := 10.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("Effects")
	_ensure_bus("Cats")
	_build_effects()
	for track in ["menu", "workshop", "garden", "hangar", "golden"]:
		music[track] = _make_music(track)
	for zone in ["workshop", "garden", "hangar"]:
		ambience[zone] = _make_ambience(zone)
	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.name = "EffectPlayer_%02d" % i
		p.bus = "Effects"
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	ambience_player = AudioStreamPlayer.new()
	ambience_player.bus = "Effects"
	ambience_player.volume_db = -20.0
	add_child(ambience_player)
	set_location("menu")


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")


func _build_effects() -> void:
	var names := [
		"ui_click", "footstep_wood", "footstep_grass", "footstep_concrete",
		"yarn_pickup", "yarn_drop", "stitch", "thread_pull", "row_complete",
		"craft_finish", "quality_bad", "quality_simple", "quality_good",
		"quality_excellent", "quality_ideal", "door_open", "door_close",
		"mirror_shimmer", "coin_cash", "upgrade_purchase", "reputation_up",
		"new_order", "customer_warning", "clock_tick", "cat_meow", "cat_purr",
		"cat_happy", "cat_disappointed", "cat_chat", "cat_step", "bird_chirp",
		"golden_chime", "workbench_start", "toy_pickup", "toy_place",
		"seat_sit", "sleep_start", "wake_up", "night_bell"
	]
	for name in names:
		effects[name] = _make_effect(name)


func _make_effect(name: String) -> AudioStreamWAV:
	var duration := 0.52
	if name in ["ui_click", "footstep_wood", "footstep_grass", "footstep_concrete", "clock_tick", "cat_step"]:
		duration = 0.16
	elif name in ["stitch", "thread_pull", "bird_chirp", "workbench_start"]:
		duration = 0.40
	elif name.begins_with("quality_") or name in ["craft_finish", "golden_chime", "row_complete", "mirror_shimmer", "new_order"]:
		duration = 0.72
	var count := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(RATE)
		var phase := float(i) / float(maxi(1, count - 1))
		var fade := pow(maxf(0.0, 1.0 - phase), 1.65)
		var noise := sin(float(i) * 12.9898) * sin(float(i) * 78.233)
		var sample := _sample(name, t, phase, fade, noise)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream


func _sample(name: String, t: float, p: float, fade: float, noise: float) -> float:
	match name:
		"ui_click":
			return sin(TAU * (880.0 - 250.0 * p) * t) * fade * 0.2
		"footstep_wood":
			return (sin(TAU * 105.0 * t) * 0.32 + noise * 0.08) * fade
		"footstep_grass":
			return (sin(TAU * 145.0 * t) * 0.15 + noise * 0.16) * fade
		"footstep_concrete":
			return (sin(TAU * 82.0 * t) * 0.35 + noise * 0.08) * fade
		"yarn_pickup":
			return (sin(TAU * (400.0 + p * 620.0) * t) * 0.20 + sin(TAU * 1200.0 * t) * 0.05 + noise * 0.03) * fade
		"yarn_drop":
			return (sin(TAU * (180.0 - p * 50.0) * t) * 0.24 + noise * 0.12) * fade
		"stitch":
			return (sin(TAU * 1400.0 * t) * 0.11 + sin(TAU * 650.0 * t) * 0.07) * fade
		"thread_pull":
			return (sin(TAU * (300.0 + p * 250.0) * t) * 0.13 + noise * 0.04) * fade
		"row_complete", "quality_excellent":
			return (sin(TAU * 523.25 * t) + sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t)) * fade * 0.065
		"craft_finish", "golden_chime", "quality_ideal":
			var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
			var pitch := notes[mini(3, int(p * 4.0))]
			if name == "golden_chime":
				pitch *= 1.12
			return (sin(TAU * pitch * t) + sin(TAU * pitch * 2.0 * t) * 0.18) * fade * 0.16
		"quality_bad":
			return sin(TAU * (230.0 - p * 70.0) * t) * fade * 0.18
		"quality_simple":
			return sin(TAU * 392.0 * t) * fade * 0.13
		"quality_good":
			return (sin(TAU * 440.0 * t) + sin(TAU * 554.37 * t)) * fade * 0.08
		"door_open", "door_close":
			return (sin(TAU * (160.0 + 110.0 * sin(p * PI)) * t) * 0.14 + noise * 0.12 + (sin(TAU * 72.0 * t) * 0.15 if p > 0.72 else 0.0)) * fade
		"mirror_shimmer":
			return (sin(TAU * (1150.0 + p * 900.0) * t) + sin(TAU * (1680.0 + p * 600.0) * t) * 0.3) * fade * 0.08
		"coin_cash":
			return sin(TAU * (880.0 if p < 0.42 else 1174.66) * t) * fade * 0.17
		"upgrade_purchase":
			return sin(TAU * (440.0 + 650.0 * p) * t) * fade * 0.15
		"reputation_up":
			return (sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t) + sin(TAU * 987.77 * t)) * fade * 0.06
		"new_order":
			return (sin(TAU * 880.0 * t) + sin(TAU * 1108.73 * t) * 0.55) * fade * 0.10
		"customer_warning":
			return sin(TAU * 620.0 * t) * fade * 0.15 * (1.0 if fposmod(p * 3.0, 1.0) < 0.45 else 0.0)
		"clock_tick":
			return (noise * 0.15 + sin(TAU * 2050.0 * t) * 0.035) * fade
		"cat_meow", "cat_chat", "cat_happy", "cat_disappointed":
			var pitch := 610.0 - 240.0 * p + sin(p * PI) * 65.0
			if name == "cat_happy":
				pitch += 280.0
			elif name == "cat_disappointed":
				pitch -= 90.0
			elif name == "cat_chat":
				pitch += sin(t * 18.0) * 95.0
			return (sin(TAU * pitch * t) + sin(TAU * pitch * 2.1 * t) * 0.38 + sin(TAU * pitch * 2.8 * t) * 0.12) * fade * 0.13
		"cat_purr":
			return (sin(TAU * 72.0 * t) * (0.5 + 0.5 * absf(sin(TAU * 26.0 * t))) + noise * 0.15) * fade * 0.15
		"cat_step":
			return (sin(TAU * 125.0 * t) * 0.12 + noise * 0.05) * fade
		"bird_chirp":
			return (sin(TAU * (1700.0 + p * 900.0) * t) + sin(TAU * (2450.0 - p * 500.0) * t) * 0.25) * fade * 0.07
		"workbench_start":
			return (sin(TAU * (420.0 + p * 180.0) * t) * 0.14 + noise * 0.03) * fade
		"seat_sit":
			return (sin(TAU * 320.0 * t) + sin(TAU * 440.0 * t) * 0.35) * fade * 0.10
		"sleep_start":
			return (sin(TAU * (330.0 + p * 220.0) * t) + sin(TAU * (494.0 + p * 140.0) * t)) * fade * 0.06
		"wake_up":
			return (sin(TAU * 523.25 * t) + sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t)) * fade * 0.06
		"night_bell":
			return (sin(TAU * 392.0 * t) + sin(TAU * 587.33 * t) * 0.55) * fade * 0.06
		"toy_pickup":
			return sin(TAU * (520.0 + p * 250.0) * t) * fade * 0.12
		"toy_place":
			return (sin(TAU * (230.0 - p * 45.0) * t) * 0.13 + noise * 0.03) * fade
		_:
			return sin(TAU * 440.0 * t) * fade * 0.08


func _chords(track: String) -> Array:
	match track:
		"garden":
			return [[261.63, 329.63, 392.0], [196.0, 246.94, 293.66], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63]]
		"hangar":
			return [[293.66, 349.23, 440.0], [233.08, 293.66, 349.23], [261.63, 311.13, 392.0], [220.0, 261.63, 329.63]]
		"golden":
			return [[261.63, 329.63, 392.0], [293.66, 369.99, 440.0], [329.63, 415.30, 493.88], [392.0, 493.88, 587.33]]
		"menu":
			return [[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
		_:
			return [[196.0, 246.94, 293.66], [146.83, 196.0, 246.94], [164.81, 207.65, 246.94], [130.81, 164.81, 196.0]]


func _melody(track: String) -> Array[float]:
	match track:
		"garden":
			return [783.99, 880.0, 783.99, 659.25, 587.33, 659.25, 783.99, 880.0, 698.46, 783.99, 880.0, 987.77, 659.25, 587.33, 523.25, 587.33]
		"hangar":
			return [587.33, 523.25, 440.0, 523.25, 466.16, 523.25, 587.33, 523.25, 523.25, 466.16, 392.0, 466.16, 440.0, 392.0, 349.23, 392.0]
		"golden":
			return [523.25, 659.25, 783.99, 1046.5, 587.33, 739.99, 880.0, 1174.66, 659.25, 830.61, 987.77, 1318.51, 783.99, 987.77, 1174.66, 1567.98]
		"menu":
			return [523.25, 659.25, 783.99, 659.25, 523.25, 587.33, 659.25, 783.99, 698.46, 659.25, 587.33, 523.25, 493.88, 587.33, 659.25, 587.33]
		_:
			return [392.0, 493.88, 587.33, 493.88, 440.0, 493.88, 659.25, 587.33, 523.25, 587.33, 659.25, 587.33, 392.0, 440.0, 493.88, 440.0]


func _make_music(track: String) -> AudioStreamWAV:
	var chords := _chords(track)
	var melody := _melody(track)
	var count := int(RATE * LOOP_TIME)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var time := float(i) / float(RATE)
		var chord_index := mini(3, int(time / 2.0))
		var chord: Array = chords[chord_index]
		var pad := 0.0
		for pitch in chord:
			pad += sin(TAU * float(pitch) * time) * 0.018
		var beat_index := mini(3, int(fposmod(time, 2.0) / 0.5))
		var note_pitch := melody[chord_index * 4 + beat_index]
		var note_phase := fposmod(time, 0.5) / 0.5
		var note_env := pow(maxf(0.0, sin(PI * note_phase)), 1.2)
		var lead := sin(TAU * note_pitch * time) * note_env * 0.075
		var fade := minf(1.0, minf(time / 0.18, (LOOP_TIME - time) / 0.18))
		data.encode_s16(i * 2, int(clampf((pad + lead) * maxf(0.0, fade), -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	return stream


func _make_ambience(zone: String) -> AudioStreamWAV:
	var count := RATE * 4
	var data := PackedByteArray()
	data.resize(count * 2)
	var filtered := 0.0
	for i in range(count):
		var time := float(i) / float(RATE)
		var noise := sin(float(i) * 18.113) * sin(float(i) * 7.731)
		filtered = lerpf(filtered, noise, 0.025)
		var sample := filtered * 0.03
		if zone == "workshop":
			sample += sin(TAU * 58.0 * time) * 0.010
		elif zone == "garden":
			sample += sin(TAU * 0.32 * time) * 0.015 + sin(TAU * 1.4 * time) * 0.006
		else:
			sample += sin(TAU * 42.0 * time) * 0.015 + sin(TAU * 84.0 * time) * 0.007
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


func play_sound(name: String, bus_name: String = "Effects", volume_db: float = 0.0) -> void:
	if not effects.has(name):
		return
	var selected: AudioStreamPlayer
	for candidate in players:
		if not candidate.playing:
			selected = candidate
			break
	if selected == null:
		if players.size() < 18:
			selected = AudioStreamPlayer.new()
			add_child(selected)
			players.append(selected)
		else:
			selected = players[cursor % players.size()]
			cursor += 1
	selected.stop()
	selected.bus = bus_name
	selected.stream = effects[name] as AudioStreamWAV
	selected.volume_db = volume_db
	selected.play()


func play_3d(name: String, position: Vector3, bus_name: String = "Cats", volume_db: float = -2.0) -> void:
	if not effects.has(name):
		return
	var spatial := AudioStreamPlayer3D.new()
	spatial.stream = effects[name] as AudioStreamWAV
	spatial.bus = bus_name
	spatial.volume_db = volume_db
	spatial.unit_size = 4.0
	spatial.max_distance = 34.0
	add_child(spatial)
	spatial.global_position = position
	spatial.finished.connect(spatial.queue_free)
	spatial.play()


func play_ui_click() -> void:
	play_sound("ui_click", "Effects", -4.0)


func set_location(target_location: String) -> void:
	var target := target_location if music.has(target_location) else "workshop"
	if target == location:
		return
	location = target
	music_player.stop()
	music_player.stream = music[target] as AudioStreamWAV
	music_player.volume_db = -12.0 if target == "golden" else -16.0
	music_player.play()
	var ambience_zone := "garden" if target == "golden" else target
	ambience_player.stop()
	if ambience.has(ambience_zone) and target != "menu":
		ambience_player.stream = ambience[ambience_zone] as AudioStreamWAV
		ambience_player.play()
	else:
		ambience_player.stream = null
	bird_timer = 8.0


func play_golden_discovery(position: Vector3) -> void:
	set_location("golden")
	play_sound("golden_chime", "Effects", -1.0)
	play_3d("cat_happy", position, "Cats", -2.0)


func set_category_volume(bus_name: String, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(clampi(percent, 0, 100)) / 100.0, 0.0001)))


func get_category_volume(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return 0
	return clampi(roundi(db_to_linear(AudioServer.get_bus_volume_db(index)) * 100.0), 0, 100)


func has_sound(name: String) -> bool:
	return effects.has(name)


func has_music(name: String) -> bool:
	return music.has(name)


func _process(delta: float) -> void:
	if location != "garden":
		return
	bird_timer -= delta
	if bird_timer > 0.0:
		return
	var player_node := get_tree().get_first_node_in_group("player") as Node3D
	if player_node != null:
		var bird_position := player_node.global_position + Vector3(randf_range(-5.0, 5.0), randf_range(3.0, 6.0), randf_range(-4.0, 4.0))
		play_3d("bird_chirp", bird_position, "Effects", -14.0)
	bird_timer = randf_range(9.0, 17.0)
