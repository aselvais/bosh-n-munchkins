extends Node
## Procedural chiptune sound effects and music (autoload "Sfx").
## Everything is synthesised at startup, so the game ships with no audio files.

const RATE := 22050

var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _voice: AudioStreamPlayer

const MUSIC_DB := -14.0
const MUSIC_DUCKED_DB := -24.0   # music level while a voice line is speaking
var _tracks := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)
	_voice = AudioStreamPlayer.new()
	_voice.volume_db = -2.0
	_voice.finished.connect(_duck_music.bind(false))
	add_child(_voice)
	_build_sounds()


func play(sound_name: String, pitch := 1.0) -> void:
	if not _sounds.has(sound_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _sounds[sound_name]
			p.pitch_scale = pitch
			p.play()
			return


## Tracks that come from recorded files (Suno). Anything else is synthesised below.
const MUSIC_FILES := {
	"level": "res://assets/music/level1.mp3",
	"menu": "res://assets/music/menu.mp3",
}


func play_music(track: String) -> void:
	if not _tracks.has(track):
		_tracks[track] = _load_music_file(track) if MUSIC_FILES.has(track) else _render_track(track)
	if _music.stream == _tracks[track] and _music.playing:
		return
	_music.stream = _tracks[track]
	_music.play()


func _load_music_file(track: String) -> AudioStream:
	var stream := load(MUSIC_FILES[track]) as AudioStreamMP3
	stream.loop = true
	return stream


func stop_music() -> void:
	_music.stop()


## Plays a recorded voice line (a narration file) over the music, which is turned down while it speaks.
func play_voice(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	_voice.stream = load(path)
	_voice.play()
	_duck_music(true)


func stop_voice() -> void:
	_voice.stop()
	_duck_music(false)


func _duck_music(ducked: bool) -> void:
	create_tween().tween_property(_music, "volume_db", MUSIC_DUCKED_DB if ducked else MUSIC_DB, 0.4)


# ---------------------------------------------------------------- synthesis

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w


## Frequency sweep with square / noise / triangle wave and a linear decay.
func _sweep(f0: float, f1: float, dur: float, wave := "square", vol := 0.5) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var noise_val := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		phase += f / RATE
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"tri":
				s = 4.0 * absf(fmod(phase, 1.0) - 0.5) - 1.0
			"noise":
				if fmod(phase, 1.0) < f / RATE:
					noise_val = randf() * 2.0 - 1.0
				s = noise_val
		out[i] = s * vol * (1.0 - t)
	return out


func _build_sounds() -> void:
	_sounds["jump"] = _wav(_sweep(220, 520, 0.12, "square", 0.3))
	_sounds["throw"] = _wav(_sweep(900, 300, 0.08, "square", 0.25))
	_sounds["hit"] = _wav(_sweep(3000, 400, 0.12, "noise", 0.5))
	_sounds["kill"] = _wav(_sweep(600, 80, 0.25, "square", 0.35))
	_sounds["hurt"] = _wav(_sweep(1800, 200, 0.45, "noise", 0.6))
	_sounds["armor"] = _wav(_sweep(400, 1200, 0.35, "square", 0.3))
	_sounds["pickup"] = _wav(_sweep(700, 1400, 0.15, "tri", 0.6))
	_sounds["boom"] = _wav(_sweep(1200, 40, 0.6, "noise", 0.8))
	_sounds["rise"] = _wav(_sweep(80, 160, 0.4, "noise", 0.3))
	_sounds["select"] = _wav(_sweep(500, 1000, 0.07, "square", 0.3))
	_sounds["die"] = _wav(_sweep(500, 60, 1.2, "square", 0.35))
	_sounds["crow"] = _wav(_sweep(1500, 900, 0.18, "noise", 0.4))


# ---------------------------------------------------------------- music

const NOTE_NAMES := {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


func _freq(note: String) -> float:
	if note == "-":
		return 0.0
	var octave := int(note.right(1))
	var semi: int = NOTE_NAMES[note.left(note.length() - 1)]
	var midi := (octave + 1) * 12 + semi
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


## Renders a two-voice loop: melody (square) over bass (triangle). Each list item is one step.
func _render_track(track: String) -> AudioStreamWAV:
	var melody: PackedStringArray
	var bass: PackedStringArray
	var step := 0.16
	if track == "menu":
		step = 0.22
		melody = ("D5 - F5 - A5 - G5 F5 E5 - C#5 - E5 - A4 - - - " +
			"D5 - F5 - A5 - A#5 A5 G5 - F5 - E5 - D5 - - - " +
			"F5 - E5 - D5 - C5 - A#4 - A4 - G4 - A4 - " +
			"D5 - C#5 - D5 - E5 - F5 E5 D5 - C#5 - D5 -").split(" ")
		bass = ("D3 - D3 - D3 - D3 - A2 - A2 - A2 - A2 - " +
			"D3 - D3 - D3 - D3 - A2 - A2 - D3 - D3 - " +
			"A#2 - A#2 - F2 - F2 - G2 - G2 - A2 - A2 - " +
			"D3 - D3 - A#2 - A#2 - A2 - A2 - D3 - D3 -").split(" ")
	elif track == "boss":
		step = 0.12
		melody = ("D5 D5 - D5 D#5 - D5 - C5 - A#4 - C5 - D5 - " +
			"D5 D5 - D5 F5 - D#5 - D5 - C5 - A#4 - A4 - " +
			"G5 G5 - G5 F5 - D#5 - D5 - C5 - D5 - D#5 - " +
			"D5 - A4 - D5 - A4 - D5 - F5 - D5 - - -").split(" ")
		bass = ("D2 D3 D2 D3 D2 D3 D2 D3 A#1 A#2 A#1 A#2 C2 C3 D2 D3 " +
			"D2 D3 D2 D3 D2 D3 D2 D3 A#1 A#2 A#1 A#2 A1 A2 A1 A2 " +
			"G1 G2 G1 G2 G1 G2 G1 G2 C2 C3 C2 C3 D2 D3 D2 D3 " +
			"D2 D3 D2 D3 D2 D3 D2 D3 A1 A2 A1 A2 D2 D3 D2 D3").split(" ")
	else:
		# level theme: driving minor march
		melody = ("A4 - C5 - E5 - D5 C5 B4 - C5 - A4 - - - " +
			"A4 - C5 - E5 - F5 E5 D5 - E5 - - - - - " +
			"F5 - E5 - D5 - C5 - B4 - C5 - D5 - B4 - " +
			"A4 - E5 - A5 - G5 E5 F5 - D5 - E5 - - - " +
			"C5 - D5 - E5 - G5 - F5 - E5 - D5 - C5 - " +
			"B4 - C5 - D5 - E5 - C5 - B4 - A4 - - -").split(" ")
		bass = ("A2 A2 E3 A2 A2 A2 E3 A2 F2 F2 C3 F2 E2 E2 B2 E2 " +
			"A2 A2 E3 A2 A2 A2 E3 A2 D2 D2 A2 D2 E2 E2 B2 E2 " +
			"D2 D2 A2 D2 C2 C2 G2 C2 G2 G2 D3 G2 E2 E2 B2 E2 " +
			"A2 A2 E3 A2 C3 C3 G3 C3 D3 D3 A3 D3 E2 E2 B2 E2 " +
			"C3 C3 G3 C3 C3 C3 G3 C3 F2 F2 C3 F2 G2 G2 D3 G2 " +
			"E2 E2 B2 E2 E2 E2 B2 E2 A2 A2 E3 A2 A2 A2 E3 A2").split(" ")
	var steps := maxi(melody.size(), bass.size())
	var per := int(step * RATE)
	var out := PackedFloat32Array()
	out.resize(steps * per)
	var mel_f := 0.0
	var bass_f := 0.0
	var mel_phase := 0.0
	var bass_phase := 0.0
	var mel_age := 0
	var bass_age := 0
	for s in steps:
		var mn: String = melody[s % melody.size()] if s < melody.size() else "-"
		var bn: String = bass[s % bass.size()] if s < bass.size() else "-"
		if mn != "-" and mn != "":
			mel_f = _freq(mn)
			mel_age = 0
		if bn != "-" and bn != "":
			bass_f = _freq(bn)
			bass_age = 0
		for i in per:
			var idx := s * per + i
			var v := 0.0
			if mel_f > 0.0:
				mel_phase += mel_f / RATE
				var env := maxf(0.0, 1.0 - float(mel_age) / (RATE * 0.5))
				v += (0.18 if fmod(mel_phase, 1.0) < 0.25 else -0.18) * env
			if bass_f > 0.0:
				bass_phase += bass_f / RATE
				var benv := maxf(0.2, 1.0 - float(bass_age) / (RATE * 0.4))
				v += (4.0 * absf(fmod(bass_phase, 1.0) - 0.5) - 1.0) * 0.3 * benv
			mel_age += 1
			bass_age += 1
			out[idx] = v
	return _wav(out, true)
