extends Node

const RATE := 24000
const CHORD_SECONDS := 11.0
const CHORDS := [
	[38, 57, 62, 64, 65, 69], # D minor add9
	[34, 53, 57, 58, 62, 65], # B-flat major 7
	[41, 57, 60, 64, 65, 69], # F major 7
	[36, 55, 60, 62, 64, 67], # C add9
	[38, 53, 57, 62, 65, 74], # D minor
]
const PLUCK_TIMES := [0.25, 1.0, 1.8, 3.05, 4.25, 5.2, 6.4, 7.45, 8.3, 9.4]
const PLUCK_NOTES := [1, 2, 3, 4, 5, 3, 4, 2, 1, 3]

var player := AudioStreamPlayer.new()
var frames_written := 0
var sample_index := 0
var playback: AudioStreamGeneratorPlayback
var frequencies: Array[PackedFloat64Array] = []


func _ready() -> void:
	for chord in CHORDS:
		var notes := PackedFloat64Array()
		for note in chord:
			notes.append(440.0 * pow(2.0, (note - 69.0) / 12.0))
		frequencies.append(notes)
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = RATE
	stream.buffer_length = .22
	player.stream = stream
	add_child(player)


func start() -> void:
	sample_index = 0
	frames_written = 0
	player.play()
	playback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	_fill_buffer()


func stop() -> void:
	player.stop()
	playback = null


func _process(_delta: float) -> void:
	_fill_buffer()


func _fill_buffer() -> void:
	if playback == null:
		return
	var count := playback.get_frames_available()
	if count > 0 and playback.push_buffer(make_audio_frames(count)):
		frames_written += count


func make_audio_frames(count: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(count)
	for i in range(count):
		var time := float(sample_index + i) / RATE
		var chord := int(time / CHORD_SECONDS) % CHORDS.size()
		var t := fmod(time, CHORD_SECONDS)
		var notes := frequencies[chord]
		var vibrato := sin(t * TAU * 4.8) * .056
		var bow := t * TAU * notes[0] + vibrato
		var envelope := smoothstep(0.0, 1.15, t) * (1.0 - smoothstep(8.75, CHORD_SECONDS, t))
		var cello := (sin(bow) + .31 * sin(2.0 * bow) + .22 * sin(3.0 * bow)
				+ .08 * sin(5.0 * bow)) * envelope * .115
		var frame := Vector2(cello * .98, cello * .83)
		for pluck in range(PLUCK_TIMES.size()):
			var age: float = t - PLUCK_TIMES[pluck]
			if age < 0.0 or age > 2.1:
				continue
			var p := age * TAU * notes[PLUCK_NOTES[pluck]]
			var attack := minf(1.0, age * 170.0)
			var harp := (sin(p) + .32 * sin(p * 2.005) + .12 * sin(p * 3.016)) * exp(-age * 3.2)
			var pan := .36 + float(pluck % 3) * .17
			frame += Vector2(pan, 1.0 - pan) * harp * attack * .16
		result[i] = frame
	sample_index += count
	return result
