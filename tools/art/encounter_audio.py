"""Run python3 tools/art/encounter_audio.py to bake the encounter cues with NumPy."""
import wave

import numpy as np

from gather_audio import tone
from rain_audio import AUDIO, RATE, burst, level, noise, rng


def snort(duration, pitch):
    """Rough, uneven pulses through two nasal resonances with a breathy tail."""
    t = np.arange(round(duration * RATE)) / RATE
    u = t / duration
    hz = pitch * (1.24 - .48 * u + .12 * np.sin(11 * u) + .06 * noise(len(t), 12, 57))
    phase = 2 * np.pi * np.cumsum(hz) / RATE
    pulses = np.maximum(0, np.sin(phase)) ** 6
    signal = pulses * (1 + .53 * noise(len(t), 15, 75)) + .25 * noise(len(t), 90, 2200)
    freq = np.fft.rfftfreq(len(t), 1 / RATE)
    gain = 1 / (1 + ((freq - 490) / 115) ** 2) + .52 / (1 + ((freq - 1120) / 185) ** 2)
    grunt = np.fft.irfft(np.fft.rfft(signal) * gain, n=len(t))
    return np.sin(np.pi * u) * (level(grunt, .38) + u * .16 * noise(len(t), 440, 1650))


def render(kind, duration, rms):
    samples = np.zeros(round(duration * RATE))

    def add(delay, sound):
        start = round(delay * RATE)
        target = samples[start:start + len(sound)]
        target += sound[:len(target)]

    if kind == "tracks":
        for _ in range(54):
            add(rng.uniform(0, .23), .15 * burst(720, 3550, rng.uniform(.003, .017)))
        add(.19, snort(.24, 91))
        add(.46, .52 * snort(.14, 82))
    elif kind == "roll":
        # Shortening intervals between bounces and a quiet final wobble.
        for i, at in enumerate([0, .063, .119, .165, .202, .23, .248, .261]):
            hz = rng.uniform(570, 860)
            gain = .84 ** i
            add(at, gain * burst(470, 3650, .004))
            add(at, gain * tone(hz, .01, bend=.08))
            add(at, gain * .5 * tone(hz * 2.2, .007))
            add(at, gain * .45 * tone(290, .018))
    elif kind in ("swing", "miss"):
        bands = [290, 520, 1150, 730] if kind == "swing" else [1460, 860, 480, 290]
        for i, center in enumerate(bands):
            add(i * .035, burst(center * .65, center * 1.3, .031, .022))
    elif kind == "gore":
        add(0, burst(91, 325, .045, .012))
        add(.018, snort(.31, 113))
        add(.149, .46 * burst(130, 1220, .053, .02))
    elif kind == "hit":
        add(0, .68 * burst(310, 2650, .011))
        add(.004, .82 * burst(127, 440, .028))
        add(.008, tone(123, .037, bend=1.4))
        add(.048, .19 * burst(475, 3500, .023, .01))
    else:
        # Echo the rising fifth of the pickup cue. The defeat cadence sinks
        # into the lower register, where the final note lingers a little.
        notes = {"heal": [659, 880, 1109], "victory": [440, 554, 659, 880],
                 "defeat": [440, 330, 293, 220]}[kind]
        for i, hz in enumerate(notes):
            at = i * (.076 if kind == "heal" else .113)
            decay = .15 if i == len(notes) - 1 else .084
            add(at, tone(hz, decay, .009))
            add(at, .32 * tone(hz * 2.01, .057, .004))
            add(at, .13 * tone(hz * 3.02, .034, .003))
        add(.04, .25 * burst(360, 2180, .127, .064))

    samples[-480:] *= np.linspace(1, 0, 480)
    samples = level(samples, rms)
    return samples / max(1, np.max(np.abs(samples)) / .48)


if __name__ == "__main__":
    for name, length, gain in [
        ("tracks", .63, .040), ("roll", .34, .041), ("swing", .28, .042),
        ("miss", .25, .035), ("gore", .39, .054), ("hit", .24, .056),
        ("heal", .61, .042), ("victory", .92, .048), ("defeat", .92, .044),
    ]:
        pcm = render(name, length, gain)
        with wave.open(str(AUDIO / f"{name}.wav"), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", ""))
            output.writeframes((pcm * 32767).astype("<i2").tobytes())
