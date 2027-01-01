extends Node
## Sample-by-sample foley keeps brass, paper and key contacts independent of frame rate.

const RATE := 24000.0
const DURATIONS := {"brass": 0.060, "wax": 0.320, "tick": 0.072, "morse": 0.105}
var last_cue := ""
var generator := AudioStreamGenerator.new()
var playback: AudioStreamGeneratorPlayback
var voices: Array[Dictionary] = []
var noise := RandomNumberGenerator.new()


func _ready() -> void:
    noise.seed = 1919
    generator.mix_rate = RATE
    generator.buffer_length = 0.046
    if DisplayServer.get_name() != "headless":
        var speaker := AudioStreamPlayer.new()
        speaker.stream = generator
        add_child(speaker)
        speaker.play()
        playback = speaker.get_stream_playback() as AudioStreamGeneratorPlayback


func cue(kind: String, pitch := 1.0) -> void:
    last_cue = kind
    voices.append({"kind": kind, "pitch": pitch, "sample": 0})


func remaining() -> int:
    var samples := 0
    for voice in voices:
        samples = maxi(samples, int(DURATIONS[voice.kind] * RATE) - voice.sample)
    return samples


func next_sample() -> Vector2:
    var wave := 0.0
    for i in range(voices.size() - 1, -1, -1):
        var voice: Dictionary = voices[i]
        var t: float = voice.sample / RATE
        var p: float = voice.pitch
        var grit := noise.randf_range(-1.0, 1.0)
        match voice.kind:
            "brass":
                wave += (sin(TAU * 1860.0 * p * t) * 0.19 + grit * 0.25) * exp(-92.0 * t)
                wave += sin(TAU * 685.0 * p * t) * 0.15 * exp(-57.0 * t)
            "wax":
                var crumble := pow(absf(sin(TAU * 19.0 * t + sin(43.0 * t))), 12.0)
                wave += grit * (0.55 * exp(-73.0 * t) + 0.27 * crumble * exp(-8.0 * t))
            "tick":
                wave += sin(TAU * 340.0 * p * t) * 0.27 * exp(-89.0 * t)
                wave += (sin(TAU * 2270.0 * p * t) * 0.17 + grit * 0.13) * exp(-129.0 * t)
            "morse":
                var envelope := smoothstep(0.0, 0.004, t) * (1.0 - smoothstep(0.088, 0.105, t))
                wave += sin(TAU * 645.0 * t) * 0.32 * envelope + grit * 0.12 * exp(-220.0 * t)
        voice.sample += 1
        if t >= DURATIONS[voice.kind]:
            voices.remove_at(i)
    return Vector2(0.78, 0.72) * clampf(wave, -0.95, 0.95)


func _process(_delta: float) -> void:
    if playback:
        for frame in playback.get_frames_available():
            playback.push_frame(next_sample())
