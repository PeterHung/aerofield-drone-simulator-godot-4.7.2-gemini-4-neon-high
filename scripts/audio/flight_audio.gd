class_name FlightAudio
extends Node
## Local synthesized audio (rotor hum, feedback tones, soft background music)
## and OS-native Chinese TTS. Defaults strictly muted; zero network/mic usage.

const SAMPLE_RATE := 22050.0
const MUSIC_NOTES: Array[float] = [261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0, 349.23]

var effects_enabled: bool = false
var music_enabled: bool = false
var voice_enabled: bool = false
var focused: bool = true
var voice_status: String = ""
var voice_id: String = ""

var motor_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var tone_player: AudioStreamPlayer
var motor_playback: AudioStreamGeneratorPlayback
var music_playback: AudioStreamGeneratorPlayback

var motor_phase: float = 0.0
var music_phase: float = 0.0
var motor_level: float = 0.0
var motor_freq: float = 80.0
var music_time: float = 0.0


func _ready() -> void:
	motor_player = _create_generator(-20.0)
	music_player = _create_generator(-27.0)
	if motor_player.playing:
		motor_playback = motor_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if music_player.playing:
		music_playback = music_player.get_stream_playback() as AudioStreamGeneratorPlayback

	tone_player = AudioStreamPlayer.new()
	tone_player.volume_db = -14.0
	add_child(tone_player)
	refresh_voices()


func _create_generator(volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = SAMPLE_RATE
	stream.buffer_length = 0.08
	player.stream = stream
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.volume_db = volume_db
	add_child(player)
	if DisplayServer.get_name() != "headless":
		player.play()
	return player


func refresh_voices() -> void:
	voice_id = ""
	if DisplayServer.get_name() != "headless":
		var zh_voices := DisplayServer.tts_get_voices_for_language("zh")
		if not zh_voices.is_empty():
			voice_id = zh_voices[0]
			for voice in DisplayServer.tts_get_voices():
				var lang := str(voice.get("language", "")).to_lower()
				if lang.contains("tw") or lang.contains("hant"):
					voice_id = str(voice.id)
					break
	voice_status = "中文語音可用" if not voice_id.is_empty() else "系統未提供中文語音"


func update_flight(engine: FlightEngine) -> void:
	var active_air: bool = bool(engine.flight.armed) and not engine.paused and engine.phase in ["active", "declaration", "awaitingEnd"]
	motor_level = 1.0 if active_air else 0.0
	var horiz := Vector2(engine.flight.v.x, engine.flight.v.z).length()
	motor_freq = 78.0 + horiz * 9.0 + absf(engine.flight.v.y) * 12.0


func _process(_dt: float) -> void:
	if motor_playback != null:
		var count := motor_playback.get_frames_available()
		if count > 0:
			var frames := PackedVector2Array()
			frames.resize(count)
			var gain := motor_level if (effects_enabled and focused) else 0.0
			for i in range(count):
				motor_phase = fposmod(motor_phase + TAU * motor_freq / SAMPLE_RATE, TAU)
				var s := (sin(motor_phase) * 0.32 + sin(motor_phase * 2.0) * 0.12 + sin(motor_phase * 3.0) * 0.05) * gain
				frames[i] = Vector2(s, s)
			motor_playback.push_buffer(frames)

	if music_playback != null:
		var count := music_playback.get_frames_available()
		if count > 0:
			var frames := PackedVector2Array()
			frames.resize(count)
			var active_music := music_enabled and focused
			for i in range(count):
				var note := MUSIC_NOTES[int(music_time / 0.6) % MUSIC_NOTES.size()]
				music_phase = fposmod(music_phase + TAU * note / SAMPLE_RATE, TAU)
				var env := pow(maxf(0.0, 1.0 - fposmod(music_time, 0.6) / 0.6), 2.0)
				var s := (sin(music_phase) * 0.2 + sin(music_phase * 0.5) * 0.1) * env if active_music else 0.0
				frames[i] = Vector2(s, s)
				music_time += 1.0 / SAMPLE_RATE
			music_playback.push_buffer(frames)


func beep(frequency: float = 660.0) -> void:
	if not effects_enabled or not focused:
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	var sample_count := int(SAMPLE_RATE * 0.12)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var amp := sin(TAU * frequency * float(i) / SAMPLE_RATE) * 0.3 * (1.0 - float(i) / float(sample_count))
		pcm.encode_s16(i * 2, int(amp * 32767.0))
	wav.data = pcm
	tone_player.stream = wav
	if DisplayServer.get_name() != "headless":
		tone_player.play()


func speak(message: String) -> void:
	if not voice_enabled or not focused or voice_id.is_empty() or DisplayServer.get_name() == "headless":
		return
	DisplayServer.tts_speak(message, voice_id, 70, 1.0, 0.95, 0, true)


func set_focused(is_focused: bool) -> void:
	focused = is_focused
	if not is_focused:
		stop_voice()
		if tone_player != null:
			tone_player.stop()


func stop_voice() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()


func mute_all() -> void:
	effects_enabled = false
	music_enabled = false
	voice_enabled = false
	stop_voice()
	if tone_player != null:
		tone_player.stop()


func _exit_tree() -> void:
	stop_voice()
	for player in [motor_player, music_player, tone_player]:
		if player != null:
			player.stop()
			player.stream = null
	motor_playback = null
	music_playback = null
