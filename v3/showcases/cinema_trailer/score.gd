extends AudioStreamPlayer

const SAMPLE_RATE := 22050.0
const CELLO := [50, 57, 53, 55, 52, 48, 50, 45]
const ORGAN := [[38, 50, 57, 65], [34, 53, 58, 62], [43, 50, 59, 67], [38, 54, 57, 62]]
const MARKS := [".----", ".-.-.-", "-....", ".----", ".-..-."]
const DIT := 0.087

var _morse := ""
var _cursor := 0
var _playback: AudioStreamGeneratorPlayback


func _ready() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = SAMPLE_RATE
	generator.buffer_length = 0.095
	stream = generator
	for symbols in MARKS:
		for symbol in symbols:
			_morse += ("111" if symbol == "-" else "1") + "0"
		_morse += "00"


func frame_at(seconds: float) -> int:
	return roundi(seconds * SAMPLE_RATE)


func key_down(shot_time: float) -> bool:
	var unit := floori((shot_time - 0.48) / DIT)
	return unit >= 0 and unit < _morse.length() and _morse[unit] == "1"


func sync(seconds: float, running: bool) -> void:
	_cursor = frame_at(seconds)
	if DisplayServer.get_name() == "headless":
		return
	stop()
	_playback = null
	if running:
		play()
		_playback = get_stream_playback() as AudioStreamGeneratorPlayback
		fill()


func fill() -> void:
	if _playback == null:
		return
	var count := _playback.get_frames_available()
	var samples := PackedVector2Array()
	samples.resize(count)
	for i in count:
		samples[i] = sample_at(float(_cursor) / SAMPLE_RATE, _cursor)
		_cursor += 1
	_playback.push_buffer(samples)


func _hz(note: int) -> float:
	return 440.0 * pow(2.0, float(note - 69) / 12.0)


func sample_at(time: float, frame: int) -> Vector2:
	if time >= 60.0:
		return Vector2.ZERO
	var left := 0.0
	var right := 0.0
	if time < 19.0:
		var step := 1.125
		var index := floori(time / step)
		var age := fposmod(time, step)
		var envelope := smoothstep(0.0, .17, age) * (1.0 - smoothstep(.64, step, age))
		var phase := TAU * _hz(CELLO[index % CELLO.size()]) * age + .095 * sin(TAU * 4.7 * age)
		var bow := sin(phase) + .32 * sin(phase * 2.0) + .21 * sin(phase * 3.0) + .08 * sin(phase * 5.0)
		left += bow * envelope * lerpf(.255, .096, smoothstep(8.75, 13.0, time))
	if time >= 9.0 and time < 18.5:
		var beat := fposmod(time - 9.0, .5625)
		var noise := float((frame * 3571) % 7919) / 3959.5 - 1.0
		var drum := sin(TAU * (52.0 * beat + 7.4 * (1.0 - exp(-beat * 10.0)))) * exp(-beat * 9.0)
		left += .27 * drum + .12 * noise * exp(-beat * 35.0)
		right += .051 * sin(TAU * 39.0 * time)
	if time >= 18.0 and time < 32.0:
		var hold := smoothstep(18.0, 20.8, time) * (1.0 - smoothstep(30.2, 32.0, time))
		left += hold * (.055 * sin(TAU * 293.665 * time) + .032 * sin(TAU * 587.45 * time))
		right += hold * (.047 * sin(TAU * 440.45 * time) + .027 * sin(TAU * 881.08 * time))
	if time >= 31.0 and time < 40.0:
		var clock := fposmod(time - 31.0, .75)
		left += .09 * sin(TAU * 73.416 * time) * exp(-clock * 2.6)
		if key_down(time - 31.0):
			left += .058 * sin(TAU * 568.0 * time)
			right += .028 * sin(TAU * 1136.0 * time)
	if time >= 40.0:
		var chord := mini(3, floori((time - 40.0) / 3.0))
		var age := time - 40.0 - chord * 3.0
		var swell := smoothstep(40.0, 49.3, time) * (1.0 - smoothstep(57.1, 60.0, time))
		var entrance := smoothstep(0.0, .15, age)
		for i in 4:
			var phase := TAU * _hz(ORGAN[chord][i]) * time
			var pipes := sin(phase) + .27 * sin(phase * 2.0) + swell * .13 * sin(phase * 3.0)
			left += pipes * entrance * (.028 + swell * .059)
			right += pipes * entrance * (.016 + swell * .046) * (1.0 if i % 2 == 0 else -.65)
		if time >= 49.0:
			var strike := fposmod(time - 49.0, 1.5)
			left += .16 * sin(TAU * (49.0 * strike + 4.1 * (1.0 - exp(-strike * 10.0)))) * exp(-strike * 7.2) * swell
	var fade := smoothstep(0.0, .25, time) * (1.0 - smoothstep(58.5, 60.0, time))
	return Vector2(tanh(left + right * .52), tanh(left * .76 + right)) * fade
