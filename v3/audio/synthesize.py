"""Render the original cinema stems as deterministic 48 kHz stereo PCM."""
from array import array
from math import cos, exp, pi, sin, sqrt, tanh, tau
from pathlib import Path
from random import Random
import wave

RATE = 48_000
STEMS = Path(__file__).with_name("stems")


def noise(seconds, seed, low, high, envelope, loop=False):
    """Two low-pass states isolate a soft band of noise."""
    rng = Random(seed)
    fast = slow = 0.0
    low_step = 1 - exp(-tau * low / RATE)
    high_step = 1 - exp(-tau * high / RATE)
    frames = round(seconds * RATE)
    seam = RATE // 8 if loop else 0
    samples = array("f")
    for i in range(frames + seam):
        white = rng.uniform(-1, 1)
        fast += high_step * (white - fast)
        slow += low_step * (white - slow)
        samples.append((fast - slow) * envelope(i / RATE))
    # The first frame continues from the last frame, even for coloured noise.
    for i in range(seam):
        blend = i / seam
        samples[i] = (1 - blend) * samples[frames + i] + blend * samples[i]
    return samples[:frames]


def resonances(seconds, partials, attack, decay):
    frames = round(seconds * RATE)
    return array("f", (
        sum(weight * sin(tau * frequency * t) for frequency, weight in partials)
        * min(t / attack, 1.0) * exp(-t / decay) * min((seconds - t) / 0.015, 1.0)
        for t in (i / RATE for i in range(frames))
    ))


def render(name, seconds, rms_db, ceiling, layers):
    """Layers are (mono samples, start time, pan from -1 to 1, gain)."""
    frames = round(seconds * RATE)
    stereo = array("f", [0.0]) * (frames * 2)
    for samples, start, pan, gain in layers:
        left = gain * cos((pan + 1.0) * pi / 4)
        right = gain * sin((pan + 1.0) * pi / 4)
        position = 2 * round(start * RATE)
        for sample in samples[: (len(stereo) - position) // 2]:
            stereo[position] += left * sample
            stereo[position + 1] += right * sample
            position += 2
    rms = sqrt(sum(sample * sample for sample in stereo) / len(stereo))
    drive = 10 ** (rms_db / 20) / (rms * ceiling)
    pcm = array("h", (round(32767 * ceiling * tanh(sample * drive)) for sample in stereo))
    with wave.open(str(STEMS / (name + ".wav")), "wb") as writer:
        writer.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
        writer.writeframes(pcm.tobytes())


def wet_bed(seconds, seed, low, high, spread, envelope):
    return [(noise(seconds, seed + i, low, high, envelope, loop=True), 0, pan, 1)
            for i, pan in enumerate((-spread, spread))]


def cambridge():
    wind = wet_bed(10, 1, 34, 420, 0.80,
                   lambda t: 0.65 + 0.20 * sin(tau * t / 5) + 0.15 * sin(tau * t / 10))
    render("dome_wind", 10, -18, 0.50, wind)
    tick = resonances(0.14, [(204, 0.8), (381, 0.5), (940, 0.18)], 0.003, 0.030)
    tock = resonances(0.15, [(165, 0.8), (318, 0.45), (741, 0.17)], 0.003, 0.038)
    render("pendulum", 6, -31, 0.22,
           [(tick if i % 2 == 0 else tock, i + 0.15, -0.37, 1) for i in range(6)])
    gear = resonances(0.076, [(752, 0.7), (1477, 0.26), (2191, 0.14)], 0.002, 0.013)
    render("clockwork", 6, -34, 0.18,
           [(gear, beat, 0.49, strength) for beat, strength in
            [(0.34, 0.70), (0.63, 1), (1.96, 0.46), (2.14, 0.82), (3.71, 0.63),
             (4.34, 0.86), (4.95, 0.50), (5.33, 0.72)]])


def voyage():
    ocean = []
    for seed, pan, delay in [(6, -0.86, 0), (7, 0.80, 0.6)]:
        ocean.append((noise(12, seed, 35, 650, lambda t:
                            0.36 + 0.64 * (0.5 + 0.5 * cos(tau * (t - delay) / 6)) ** 2,
                            loop=True), 0, pan, 1))
    render("atlantic", 12, -18, 0.54, ocean)
    def creak(t):
        grow = sin(pi * t / 1.2) ** 2
        base = tau * (74 * t + 11 * t * t)
        return grow * (0.7 * sin(base) + 0.19 * sin(2.93 * base) + 0.11 * sin(4.13 * base))
    timber = array("f", (creak(i / RATE) for i in range(round(1.2 * RATE))))
    render("hull", 7, -27, 0.23, [(timber, 1.3, -0.50, 1), (timber, 5.1, -0.15, 0.62)])
    chain = resonances(0.18, [(828, 0.55), (1435, 0.35), (2042, 0.20)], 0.002, 0.033)
    render("lamp_chain", 6, -33, 0.18,
           [(chain, beat, 0.47, strength) for beat, strength in
            [(0.85, 0.80), (0.90, 0.42), (3.82, 1), (3.88, 0.38), (3.99, 0.27)]])


def eclipse():
    rain = wet_bed(12, 10, 180, 2800, 0.88,
                   lambda t: 0.75 + 0.16 * cos(tau * t / 12) + 0.09 * sin(tau * t / 3))
    drip = noise(0.14, 12, 270, 1900, lambda t: min(t / 0.006, 1) * exp(-t / 0.022))
    rng = Random(13)
    rain.extend((drip, rng.uniform(0.25, 11.78), rng.uniform(-0.86, 0.86),
                 rng.uniform(0.18, 0.80)) for _ in range(90))
    thunder = noise(4, 14, 24, 170, lambda t: min(t / 0.3, 1) * exp(-t / 1.1)
                    * (0.7 + 0.3 * cos(tau * 2 * t)) * min((4 - t) / 0.5, 1))
    rain.append((thunder, 5.7, -0.74, 3))
    render("storm", 12, -21.5, 0.56, rain)
    insects = wet_bed(7, 15, 1000, 2450, 0.92, lambda t:
                       0.18 + 0.70 * (0.5 + 0.5 * cos(tau * t * 12 / 7)) ** 3
                       * (0.5 + 0.5 * cos(tau * t / 7)))
    render("insects", 7, -32, 0.16, insects)
    tick = resonances(0.105, [(615, 0.6), (1279, 0.33), (1720, 0.19)], 0.002, 0.018)
    render("chronometer", 4, -31, 0.21, [(tick, i + 0.15, 0.29, 1) for i in range(4)])
    drone = array("f", (0.74 * sin(tau * 43 * t) * (0.9 + 0.1 * cos(tau * t / 8))
                        + 0.15 * sin(tau * 64.5 * t) + 0.11 * sin(tau * 86 * t)
                        for t in (i / RATE for i in range(8 * RATE))))
    render("awe", 8, -26, 0.23, [(drone, 0, 0, 1)])


def darkroom():
    render("night_rain", 10, -21, 0.55, wet_bed(10, 18, 110, 900, 0.75,
           lambda t: 0.85 + 0.15 * cos(tau * t / 10)))
    paper = noise(4.9, 20, 360, 2600, lambda t:
                  min(t / 0.08, 1) * min((4.9 - t) / 0.25, 1)
                  * (0.3 + 0.7 * sin(tau * 1.27 * t) ** 6)
                  * (0.55 + 0.45 * sin(pi * 7.25 * t) ** 2))
    render("pen", 6, -26, 0.33, [(paper, 0.24, -0.23, 1)])
    turn = resonances(0.077, [(328, 0.4), (875, 0.55), (1537, 0.20)], 0.002, 0.016)
    render("micrometer", 1.8, -29, 0.32,
           [(turn, beat, 0.32, strength) for beat, strength in
            [(0, 0.51), (0.18, 0.73), (0.39, 1), (0.68, 0.60), (0.92, 0.73)]])
    down = resonances(0.060, [(247, 0.68), (613, 0.37), (1107, 0.21)], 0.002, 0.011)
    up = resonances(0.065, [(371, 0.68), (932, 0.37), (1351, 0.17)], 0.002, 0.012)
    layers = []
    beat = 0.18
    for letter in ["-.-.", ".-..", "---", "..-", "-.."]:  # CLOUD
        for symbol in letter:
            hold = 0.071 if symbol == "." else 0.213
            layers.extend([(down, beat, 0.54, 1), (up, beat + hold, 0.54, 0.78)])
            beat += hold + 0.071
        beat += 0.142
    render("morse", 5, -28, 0.32, layers)


def hall():
    rng = Random(21)
    murmurs = wet_bed(10, 22, 145, 780, 0.86, lambda t: 0.95 + 0.05 * cos(tau * t / 10))
    for _ in range(42):
        pitch = rng.uniform(91, 172)
        syllable = resonances(0.46, [(pitch * n, w) for n, w in
                    [(1, 0.26), (2, 0.41), (3, 0.30), (5, 0.18)]], 0.072, 0.128)
        murmurs.append((syllable, rng.uniform(0.08, 9.50), rng.uniform(-0.85, 0.85), 0.16))
    render("hall", 10, -19, 0.61, murmurs)

    claps = [noise(0.115, seed, 310, 3400, lambda t:
                   min(t / 0.0015, 1) * exp(-t / 0.018) * min((0.115 - t) / 0.02, 1))
             for seed in range(24, 32)]
    audience = []
    for i in range(560):
        t = rng.uniform(0.18, 7.8)
        swell = min(t / 1.8, 1) * min((8 - t) / 2.6, 1)
        audience.append((claps[i % len(claps)], t, rng.uniform(-0.97, 0.97),
                         swell * rng.uniform(0.2, 1)))
    render("applause", 8, -23, 0.46, audience)


def theme():
    # Original D-minor phrase, with a raised sixth and a quiet return to D.
    melody = [(0.2, 50, 3.3), (3.5, 57, 2.1), (5.6, 55, 2.0), (7.6, 53, 3.0),
              (10.6, 52, 2.0), (12.6, 55, 2.5), (15.1, 59, 1.7), (16.8, 57, 2.2),
              (19.0, 50, 3.8)]
    layers = []
    for start, note, duration in melody:
        pitch = 440 * 2 ** ((note - 69) / 12)
        bowed = array("f")
        for i in range(round(duration * RATE)):
            t = i / RATE
            vibrato = (1 - exp(-2.4 * t)) * 0.23 * sin(tau * 5.1 * t)
            phase = tau * pitch * t + vibrato
            attack = min(t / 0.26, 1)
            release = min((duration - t) / 0.40, 1)
            bowed.append(attack * release * (0.78 + 0.22 * sin(pi * t / duration))
                         * (0.69 * sin(phase) + 0.38 * sin(2 * phase + 0.22)
                            + 0.20 * sin(3 * phase) + 0.11 * sin(4 * phase + 0.41)
                            + 0.06 * sin(6 * phase)))
        layers.append((bowed, start, -0.20, 1))
    for start, notes in [(0.10, (38, 45, 53)), (3.80, (41, 48, 57)), (7.65, (34, 41, 53)),
                         (11.0, (36, 43, 52)), (15.15, (43, 50, 59)), (19.05, (38, 45, 52))]:
        for i, note in enumerate(notes):
            pitch = 440 * 2 ** ((note - 69) / 12)
            key = resonances(3.1, [(pitch, 1), (pitch * 2.002, 0.27), (pitch * 3.009, 0.11),
                                  (pitch * 4.023, 0.034)], 0.012, 0.65 - 0.06 * i)
            layers.append((key, start + 0.115 * i, 0.18 + 0.10 * i, 0.44 - 0.06 * i))
    reflections = [(0.027, -0.84, 0.15), (0.038, 0.81, 0.17), (0.071, 0.69, 0.13),
                   (0.093, -0.74, 0.11), (0.141, -0.56, 0.09), (0.183, 0.51, 0.08),
                   (0.260, 0.70, 0.055), (0.331, -0.66, 0.05), (0.447, 0.40, 0.029),
                   (0.564, -0.51, 0.018)]
    reverb = [(samples, start + delay, pan, gain * level)
              for samples, start, _, gain in layers for delay, pan, level in reflections]
    render("theme", 24, -19, 0.45, layers + reverb)


if __name__ == "__main__":
    STEMS.mkdir(exist_ok=True)
    cambridge()
    voyage()
    eclipse()
    darkroom()
    hall()
    theme()
