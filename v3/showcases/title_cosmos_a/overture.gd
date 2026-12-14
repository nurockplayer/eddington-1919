extends Node
## A sustained organ registration and bowed overtones, with stereo hall reflections.

const MIX_RATE := 24000.0
const BAR_SECONDS := 6.0
const SCORE := [
	[36, 48, 51, 55, 62],
	[32, 48, 51, 55, 63],
	[39, 46, 50, 55, 65],
	[31, 43, 50, 58, 62],
]

var playback: AudioStreamGeneratorPlayback
var silent := false
var cursor := 0
var hall := PackedVector2Array()
var registration: Array[PackedFloat64Array] = []


func _init() -> void:
	hall.resize(5717)
	for chord: Array in SCORE:
		var frequencies := PackedFloat64Array()
		for midi: int in chord:
			frequencies.append(TAU * 440.0 * pow(2.0, (midi - 69.0) / 12.0))
		registration.append(frequencies)


func _ready() -> void:
	if silent or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = 0.19
	var player := AudioStreamPlayer.new()
	player.stream = generator
	add_child(player)
	player.play()
	playback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	_process(0.0)


func _process(_delta: float) -> void:
	playback.push_buffer(generate(playback.get_frames_available()))


func set_muted(muted: bool) -> void:
	for child in get_children():
		(child as AudioStreamPlayer).volume_db = -80.0 if muted else 0.0


func generate(frames: int) -> PackedVector2Array:
	var buffer := PackedVector2Array()
	buffer.resize(frames)
	for i in range(frames):
		var t := float(cursor) / MIX_RATE
		var bar := int(t / BAR_SECONDS)
		var crossfade := smoothstep(0.0, 1.9, fmod(t, BAR_SECONDS))
		var dry := _chord(t, registration[bar % SCORE.size()]) * crossfade
		if crossfade < 1.0:
			dry += _chord(t, registration[posmod(bar - 1, SCORE.size())]) * (1.0 - crossfade)
		dry *= smoothstep(0.0, 1.7, t)
		var slot := cursor % hall.size()
		var reflection := hall[slot]
		var early := hall[posmod(cursor - 1871, hall.size())]
		hall[slot] = dry + Vector2(reflection.y, reflection.x) * 0.46
		buffer[i] = dry + reflection * 0.32 + Vector2(early.y, early.x) * 0.16
		cursor += 1
	return buffer


func _chord(t: float, notes: PackedFloat64Array) -> Vector2:
	var bass := t * notes[0]
	var stop := sin(bass) * 0.044 + sin(bass * 2.0) * 0.022
	var left := sin(t * notes[1]) * 0.023 + sin(t * notes[2] * 1.0011) * 0.017
	var right := sin(t * notes[2]) * 0.022 + sin(t * notes[3] * 0.9992) * 0.024
	var bow := t * notes[4] + sin(t * 32.8) * 0.24 + sin(t * 0.38) * 0.28
	var cello := (sin(bow) + 0.43 * sin(bow * 2.0) + 0.24 * sin(bow * 3.0)
		+ 0.14 * sin(bow * 5.0)) * (0.020 + 0.008 * sin(t * 0.91))
	return Vector2(stop + left + cello * 0.88, stop + right + cello)
