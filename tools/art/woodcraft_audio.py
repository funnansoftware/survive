"""Run python3 tools/art/woodcraft_audio.py to bake the axe cues with NumPy."""
import wave

import numpy as np

from gather_audio import tone
from rain_audio import AUDIO, RATE, burst, level, rng


def render(kind, duration, rms):
    samples = np.zeros(round(duration * RATE))

    def add(delay, sound):
        start = round(delay * RATE)
        target = samples[start:start + len(sound)]
        target += sound[:len(target)]

    def splinters(start, span, count, gain):
        for _ in range(count):
            at = start + span * rng.random()
            hz = rng.uniform(550, 1900)
            add(at, gain * rng.uniform(.2, 1) * burst(hz, hz * 3, rng.uniform(.002, .011)))

    if kind == "chop":
        # Edge strike, hollow trunk and two quieter chips scattering.
        add(0, .65 * burst(850, 4300, .006, .0004))
        add(.002, .8 * tone(464, .016, bend=.13))
        add(.003, 1.2 * tone(181, .041, bend=.34))
        add(.006, .45 * burst(120, 760, .035))
        splinters(.008, .035, 12, .31)
        for at, hz in [(.072, 832), (.12, 1150)]:
            add(at, .18 * tone(hz, .011))
            add(at, .11 * burst(950, 4200, .009))
    elif kind == "fell":
        # Layer over the last chop. Wood fibres creak faster as the tree tips.
        for u in np.linspace(0, 1, 22):
            at = .083 + .51 * (1 - (1 - u) ** 1.5) + rng.uniform(-.005, .005)
            hz = 355 - 143 * u + rng.uniform(-25, 25)
            add(at, .28 * tone(hz, .018, bend=.43))
            add(at, .21 * burst(320, 1750, .012))
        add(.37, .45 * burst(170, 1220, .17, .32))
        splinters(.26, .41, 26, .22)
        # Branches hit the ground just before the trunk. Leaves settle last.
        splinters(.71, .22, 60, .28)
        add(.78, burst(68, 318, .082, .004))
        add(.79, .49 * burst(260, 970, .058, .006))
        add(.84, .27 * burst(1020, 4900, .102, .025))
        splinters(.89, .26, 32, .11)
    elif kind == "craft":
        # Two flint taps and the pack's rising pickup motif resolving at the octave.
        for at, hz in [(0, 1150), (.094, 1490)]:
            add(at, .36 * burst(840, 4400, .007))
            add(at, .6 * tone(hz, .018))
            add(at, .48 * tone(322, .025))
        add(.125, .28 * burst(350, 2400, .043, .012))
        for at, hz in [(.18, 440), (.247, 659), (.318, 880)]:
            add(at, .32 * tone(hz, .096, .005))
            add(at, .09 * tone(2.01 * hz, .038, .003))

    samples[-480:] *= np.linspace(1, 0, 480)
    samples = level(samples, rms)
    return samples / max(1, np.max(np.abs(samples)) / .48)


if __name__ == "__main__":
    for name, length, gain in [("chop", .24, .056), ("fell", 1.25, .049), ("craft", .65, .044)]:
        pcm = render(name, length, gain)
        with wave.open(str(AUDIO / f"{name}.wav"), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", ""))
            output.writeframes((pcm * 32767).astype("<i2").tobytes())
