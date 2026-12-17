"""Bake Mosswood, Lantern Fen and the beacon with NumPy and FFmpeg/libvorbis."""
import subprocess
import wave

import numpy as np

from gather_audio import tone
from rain_audio import AUDIO, RATE, burst, level, noise, rng

TAU = np.pi * 2


def add(track, at, sound):
    # Calls and reverberation can cross the loop boundary.
    index = (round(at * RATE) + np.arange(len(sound))) % len(track)
    track[index] += sound


def open_air(track):
    # Scatter faint returns among the trunks. Independent prime loop lengths
    # keep the calls drifting against one another and the 12-second rainfall.
    result = track.copy()
    for delay in rng.uniform(.027, .46, 42):
        result += np.roll(track, round(delay * RATE)) * .14 * rng.choice([-1, 1]) * np.exp(-6 * delay)
    return result


def whistle(hz, duration, contour):
    t = np.arange(round(duration * RATE)) / RATE
    slide = np.interp(t / duration, np.linspace(0, 1, len(contour)), contour)
    pitch = hz * (slide + .012 * np.sin(TAU * t * 42) + .004 * noise(len(t), 9, 54))
    phase = TAU * np.cumsum(pitch) / RATE
    voice = np.sin(phase) + .12 * np.sin(2 * phase) + .034 * noise(len(t), 1500, 3200)
    return voice * np.sin(np.pi * t / duration) ** 1.35


def mosswood():
    bed = np.zeros(37 * RATE)
    # Short woodland songs, alternating fluted phrases and quick descending runs.
    phrases = [
        [(0, .19, [1, 1.2, 1.12, .87]), (.24, .11, [.8, 1.07, 1.21]),
         (.43, .22, [1.13, 1.18, .93, 1.05, .77])],
        [(0, .12, [.68, 1, 1.2]), (.15, .08, [1.14, .84]), (.27, .10, [1, 1.15, .65])],
        [(i * .083, .062, [1.14, 1.28, 1, .83]) for i in range(6)],
    ]
    for at, hz, song in [(1.2, 1590, 0), (2.5, 2050, 1), (6.9, 1780, 2),
                         (10, 1410, 1), (11.1, 1480, 1), (16.2, 2040, 2),
                         (19, 1850, 0), (23.1, 1620, 1), (24, 1920, 2),
                         (29.5, 1370, 0), (34.8, 1830, 1), (36.7, 1410, 0)]:
        gain = rng.uniform(.32, .75)
        for delay, length, contour in phrases[song]:
            call = whistle(hz * rng.uniform(.97, 1.03), length, contour)
            add(bed, at + delay, gain * call)
    # A woodpecker slows its drumming as the hollow trunk rings out.
    for at, strikes in [(4.6, 13), (21.5, 7), (32.2, 11)]:
        for i in range(strikes):
            gain = .8 * rng.uniform(.8, 1.1) * (1 - .46 * i / strikes)
            hz = rng.uniform(578, 624)
            add(bed, at, gain * tone(hz, .012, bend=.16))
            add(bed, at, .50 * gain * tone(2.46 * hz, .008, bend=.08))
            add(bed, at, .28 * gain * burst(910, 3070, .006))
            at += .048 + .025 * (i / strikes) ** 2 + rng.uniform(-.003, .003)
    return level(open_air(bed), .009)


def lantern_fen():
    bed = np.zeros(41 * RATE)
    # Different frogs answer each other. The squashed pitch slide rides a
    # series of throat pulses, with resonances weighted towards the middle.
    for at in [1.3, 2.6, 5.7, 8.4, 9.8, 14.2, 15, 19.5, 22.8, 23.5, 25, 29, 31.3, 35, 36.8, 40.8]:
        hz = rng.choice([238, 317, 495]) * rng.uniform(.91, 1.09)
        rate = rng.uniform(18, 36)
        gain = rng.uniform(.27, .82)
        for _ in range(rng.integers(1, 4)):
            duration = rng.uniform(.19, .43)
            t = np.arange(round(duration * RATE)) / RATE
            u = t / duration
            pulse = .5 - .5 * np.cos(TAU * rate * (t + .074 * t * u))
            pitch = hz * (1 + .24 * np.sin(np.pi * u ** .65) - .15 * u + .058 * pulse)
            phase = TAU * np.cumsum(pitch) / RATE
            call = .62 * np.sin(phase) + .88 * np.sin(2 * phase) + .38 * np.sin(3 * phase)
            call += .19 * noise(len(t), 350, 1070)
            add(bed, at, gain * call * (.13 + pulse ** 2) * np.sin(np.pi * u))
            at += duration + rng.uniform(.07, .52)
    # Short packets of cricket wing strokes fade in and out at the bank.
    for _ in range(25):
        at = rng.uniform(0, 41)
        hz = rng.uniform(2870, 4050)
        for _ in range(rng.integers(2, 7)):
            for i in range(4):
                add(bed, at + i * .022, .117 * whistle(hz, .019, [.99, 1, .99]))
            at += rng.uniform(.26, .49)
    return level(open_air(bed), .014)


def beacon():
    bed = np.zeros(round(1.85 * RATE))
    # Flint, a low rush as the brazier catches, then a suspended brass chord.
    for delay in [.01, .082]:
        add(bed, delay, .28 * burst(1200, 5400, .011))
    add(bed, .12, .52 * burst(74, 345, .186, .042))
    add(bed, .16, .13 * burst(380, 3200, .20, .07))
    for _ in range(78):
        add(bed, rng.uniform(.18, .87), .14 * burst(1800, 6200, .007))
    for at, hz in [(.21, 294), (.375, 440), (.55, 587), (.66, 740)]:
        add(bed, at, .23 * tone(hz, .19, .009))
        add(bed, at, .13 * tone(hz * 2.014, .095, .005))
    bed[-480:] *= np.linspace(1, 0, 480)
    return level(bed, .045)


if __name__ == "__main__":
    for loop in [mosswood, lantern_fen]:
        samples = loop()
        assert np.max(np.abs(samples)) < .5
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1",
             "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "4", "-fflags", "+bitexact",
             str(AUDIO / f"{loop.__name__}.ogg")], input=samples.astype("<f4").tobytes(), check=True)
    samples = beacon()
    assert np.max(np.abs(samples)) < .5
    with wave.open(str(AUDIO / "beacon.wav"), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", ""))
        output.writeframes((samples * 32767).astype("<i2").tobytes())
