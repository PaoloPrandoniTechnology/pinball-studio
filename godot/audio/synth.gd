class_name Synth
extends Node
## Tutti i suoni sono generati all'avvio: nessun file audio.

const RATE := 22050
const VOICES := 12
## ogni suono è una somma di strati [onda, frequenza iniziale, finale, durata, volume, ritardo]
const SOUNDS := {
	"launch": [["tri", 190, 45, 0.28, 0.8, 0.0], ["noise", 1200, 300, 0.2, 0.5, 0.0], ["saw", 900, 180, 0.35, 0.18, 0.0]],
	"flipper": [["tri", 150, 50, 0.09, 0.7, 0.0], ["noise", 3000, 1500, 0.04, 0.35, 0.0]],
	"bumper": [["square", 540, 110, 0.14, 0.35, 0.0], ["sine", 1600, 800, 0.08, 0.35, 0.0], ["noise", 900, 500, 0.07, 0.4, 0.0]],
	"sling": [["saw", 340, 90, 0.1, 0.3, 0.0], ["noise", 3500, 2000, 0.05, 0.3, 0.0]],
	"target": [["tri", 950, 620, 0.1, 0.5, 0.0], ["noise", 4000, 3000, 0.05, 0.25, 0.0]],
	"rollover": [["sine", 1320, 1320, 0.2, 0.35, 0.0], ["sine", 1980, 1980, 0.15, 0.2, 0.05]],
	"spinner": [["square", 760, 700, 0.025, 0.18, 0.0]],
	"kicker": [["square", 220, 460, 0.4, 0.2, 0.0]],
	"kickback": [["tri", 140, 55, 0.14, 0.8, 0.0], ["noise", 1400, 500, 0.08, 0.45, 0.0]],
	"lift": [["square", 330, 330, 0.05, 0.2, 0.0], ["square", 440, 440, 0.05, 0.2, 0.06], ["tri", 660, 660, 0.18, 0.3, 0.12]],
	"eject": [["tri", 120, 60, 0.16, 0.8, 0.0], ["noise", 1100, 600, 0.1, 0.4, 0.0]],
	"magnet": [["saw", 150, 900, 0.8, 0.18, 0.0], ["sine", 75, 450, 0.8, 0.35, 0.0]],
	"ramp": [["noise", 400, 4000, 0.45, 0.45, 0.0], ["sine", 300, 1400, 0.45, 0.3, 0.0], ["tri", 1568, 1568, 0.2, 0.3, 0.4]],
	"bank": [["tri", 523, 523, 0.14, 0.45, 0.0], ["tri", 659, 659, 0.14, 0.45, 0.08], ["tri", 784, 784, 0.14, 0.45, 0.16], ["tri", 1047, 1047, 0.3, 0.45, 0.24]],
	"lanes": [["sine", 880, 880, 0.12, 0.4, 0.0], ["sine", 1319, 1319, 0.12, 0.4, 0.07], ["sine", 1760, 1760, 0.28, 0.4, 0.14]],
	"combo": [["square", 660, 660, 0.07, 0.2, 0.0], ["square", 990, 990, 0.12, 0.2, 0.05]],
	"mission_progress": [["tri", 700, 1050, 0.2, 0.4, 0.0]],
	"mission_done": [["square", 523, 523, 0.14, 0.25, 0.0], ["square", 523, 523, 0.14, 0.25, 0.16], ["square", 784, 784, 0.5, 0.25, 0.32], ["tri", 392, 392, 0.5, 0.35, 0.32]],
	"wizard": [["saw", 220, 880, 0.9, 0.25, 0.0], ["square", 784, 784, 0.2, 0.2, 0.9], ["square", 1047, 1047, 0.7, 0.2, 1.1]],
	"multiball": [["saw", 300, 1200, 0.3, 0.25, 0.0], ["saw", 300, 1200, 0.3, 0.25, 0.3], ["saw", 300, 1200, 0.3, 0.25, 0.6], ["square", 1319, 1319, 0.5, 0.2, 0.9]],
	"multiball_end": [["tri", 784, 784, 0.12, 0.35, 0.0], ["tri", 392, 392, 0.3, 0.35, 0.1]],
	"save": [["sine", 660, 660, 0.1, 0.45, 0.0], ["sine", 990, 990, 0.1, 0.45, 0.1], ["sine", 660, 660, 0.1, 0.45, 0.2], ["sine", 990, 990, 0.2, 0.45, 0.3]],
	"drain": [["saw", 440, 40, 0.9, 0.35, 0.0], ["noise", 900, 80, 0.7, 0.35, 0.0]],
	"new_ball": [["tri", 392, 392, 0.12, 0.35, 0.0], ["tri", 523, 523, 0.22, 0.35, 0.11]],
	"game_over": [["tri", 523, 523, 0.25, 0.45, 0.0], ["tri", 415, 415, 0.25, 0.45, 0.25], ["tri", 349, 349, 0.25, 0.45, 0.5], ["tri", 262, 262, 0.8, 0.45, 0.75]],
	"nudge": [["noise", 200, 60, 0.2, 0.9, 0.0]],
	"warning": [["square", 220, 220, 0.12, 0.35, 0.0], ["square", 220, 220, 0.12, 0.35, 0.18]],
	"tilt": [["square", 110, 55, 1.2, 0.45, 0.0]],
	"click": [["sine", 900, 700, 0.05, 0.3, 0.0]],
}

var volume := 0.7
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _spring := AudioStreamPlayer.new()


func _ready() -> void:
	for name in SOUNDS:
		_streams[name] = render(SOUNDS[name])
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	var loop := render([["saw", 90, 90, 0.5, 0.2, 0.0]], false)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = loop.data.size() / 2
	_spring.stream = loop
	add_child(_spring)


static func render(layers: Array, envelope := true) -> AudioStreamWAV:
	var length := 0.0
	for l in layers:
		length = maxf(length, l[3] + l[5])
	var samples := PackedFloat32Array()
	samples.resize(int(length * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for l in layers:
		var count := int(l[3] * RATE)
		var offset := int(l[5] * RATE)
		var phase := 0.0
		var low := 0.0
		for i in count:
			var t := float(i) / count
			var freq: float = l[1] * pow(float(l[2]) / l[1], t)
			phase = fmod(phase + freq / RATE, 1.0)
			var v := 0.0
			match l[0]:
				"sine":
					v = sin(phase * TAU)
				"square":
					v = 1.0 if phase < 0.5 else -1.0
				"saw":
					v = phase * 2.0 - 1.0
				"tri":
					v = 1.0 - 4.0 * absf(phase - 0.5)
				"noise":
					# rumore filtrato passa-basso sulla frequenza
					low += (rng.randf_range(-1.0, 1.0) - low) * minf(1.0, freq * TAU / RATE)
					v = low * 1.6
			var gain := minf(1.0, i / (0.004 * RATE)) * pow(1.0 - t, 1.8) if envelope else 1.0
			if offset + i < samples.size():
				samples[offset + i] += v * gain * l[4]
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream


func play(name: String, pitch := 1.0) -> void:
	if not _streams.has(name) or volume <= 0.0:
		return
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.stream = _streams[name]
	player.pitch_scale = pitch
	player.volume_db = linear_to_db(volume * 0.7)
	player.play()


## Cigolio della molla intonato sulla carica; 0 = silenzio.
func spring(level: float) -> void:
	if level <= 0.0 or volume <= 0.0:
		_spring.stop()
		return
	_spring.pitch_scale = 0.7 + level * 2.6
	_spring.volume_db = linear_to_db(volume * (0.25 if level >= 1.0 else 0.5))
	if not _spring.playing:
		_spring.play()
