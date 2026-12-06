extends RefCounted

const SAMPLE_RATE := 22050
const TABLE_LENGTH := 2048
const CHORD_SECONDS := 3.75
const SCORE := [
	[33, 45, 52, 60, 64, 69], [29, 41, 53, 57, 60, 64],
	[26, 38, 50, 57, 65, 69], [28, 40, 52, 56, 62, 71],
	[33, 45, 52, 60, 64, 72], [31, 43, 55, 59, 62, 67],
	[29, 41, 53, 57, 64, 69], [28, 40, 52, 56, 62, 68],
]

var organ := PackedFloat32Array()
var strings := PackedFloat32Array()
var steps: Array[PackedFloat32Array] = []
var cursor := 0


func _init() -> void:
	organ.resize(TABLE_LENGTH)
	strings.resize(TABLE_LENGTH)
	for index in TABLE_LENGTH:
		var phase := TAU * index / TABLE_LENGTH
		organ[index] = (sin(phase) + 0.33 * sin(phase * 2.0) +
			0.14 * sin(phase * 3.0) + 0.10 * sin(phase * 4.0))
		strings[index] = (0.79 * sin(phase) + 0.36 * sin(phase * 2.0) +
			0.23 * sin(phase * 3.0) + 0.16 * sin(phase * 4.0) +
			0.12 * sin(phase * 5.0) + 0.085 * sin(phase * 7.0))
	for chord in SCORE:
		var rates := PackedFloat32Array()
		for note in chord:
			rates.append(TABLE_LENGTH * 440.0 * pow(2.0, (note - 69) / 12.0) / SAMPLE_RATE)
		steps.append(rates)


func voice(chord: PackedFloat32Array, sample_index: int, seconds: float) -> Vector2:
	var pedal := organ[int(sample_index * chord[0]) % TABLE_LENGTH] * 0.10
	pedal += organ[int(sample_index * chord[1]) % TABLE_LENGTH] * 0.065
	pedal += organ[int(sample_index * chord[2]) % TABLE_LENGTH] * 0.045
	var bows := Vector2.ZERO
	for i in range(3, 6):
		var phase := sample_index * chord[i]
		var expression := 0.040 + 0.012 * cos(seconds * (0.8 + i * 0.21) + i)
		bows.x += strings[int(phase * 0.9985 + 39 * i) % TABLE_LENGTH] * expression
		bows.y += strings[int(phase * 1.0017 + 61 * i) % TABLE_LENGTH] * expression
	return Vector2(pedal, pedal) + bows


func compose(count: int) -> PackedVector2Array:
	var buffer := PackedVector2Array()
	buffer.resize(count)
	for offset in count:
		var sample_index := cursor + offset
		var seconds := float(sample_index) / SAMPLE_RATE
		var chord := int(seconds / CHORD_SECONDS) % steps.size()
		var progress := fmod(seconds, CHORD_SECONDS)
		var swell := smoothstep(0.0, 0.48, progress)
		var signal_frame := voice(steps[chord], sample_index, seconds)
		if swell < 1.0 and seconds >= CHORD_SECONDS:
			var last := voice(steps[posmod(chord - 1, steps.size())], sample_index, seconds)
			signal_frame = last.lerp(signal_frame, swell)
		buffer[offset] = signal_frame * smoothstep(0.0, 0.24, seconds)
	cursor += count
	return buffer
