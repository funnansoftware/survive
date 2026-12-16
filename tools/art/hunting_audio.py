"""Run python3 tools/art/hunting_audio.py to bake the hunting and food cues with NumPy."""
import wave

import numpy as np

from gather_audio import tone
from rain_audio import AUDIO, RATE, bubble, burst, level, noise, rng


def render(kind, duration, rms):
    samples = np.zeros(round(duration * RATE))

    def add(delay, sound):
        start = round(delay * RATE)
        target = samples[start:start + len(sound)]
        target += sound[:len(target)]

    if kind == "cook":
        # A light tap on a metal rim, damped by the food going in.
        add(0, .28 * burst(450, 3500, .007))
        for hz, decay, gain in [(348, .048, .62), (838, .082, .38), (1494, .043, .25)]:
            add(.002, gain * tone(hz, decay))
        # Steam swells as the larger bubbles give way to fine crackles.
        t = np.arange(len(samples)) / RATE
        envelope = np.interp(t, [0, .05, .12, .36, .72, .8], [0, 0, 1, .62, .14, 0])
        samples += .14 * envelope * noise(len(t), 1350, 5400)
        for _ in range(125):
            at = rng.uniform(.05, .73)
            hz = rng.uniform(610, 2100)
            gain = rng.uniform(.08, .34) * (1 - at)
            add(at, gain * burst(hz, hz * 2.8, rng.uniform(.002, .012), .0004))
            add(at, gain * bubble(hz))
    elif kind == "eat":
        # A crisp first bite followed by two softer clusters of crumbs.
        for at, gain, hz in [(.012, 1, 304), (.129, .64, 242), (.232, .32, 211)]:
            add(at, gain * tone(hz, .022, bend=.44))
            add(at, gain * .52 * burst(170, 730, .029, .004))
            for _ in range(14):
                delay = rng.uniform(0, .054)
                click = burst(rng.uniform(600, 1800), 4200, rng.uniform(.002, .009), .0004)
                add(at + delay, gain * rng.uniform(.12, .38) * click)
    elif kind == "harvest":
        # Cloth gathers in two folds. A soft thump leads into the same
        # rising fifth heard when the traveller picks supplies up by hand.
        for at, hz in [(0, 480), (.088, 870)]:
            add(at, .43 * burst(hz, hz * 3, .054, .024))
            for _ in range(20):
                add(at + rng.uniform(.01, .105), .11 * burst(870, 4100, .007))
        add(.165, .58 * tone(175, .037, bend=.42))
        for at, hz in [(.205, 440), (.296, 659)]:
            add(at, .26 * tone(hz, .070, .006))
            add(at, .08 * tone(hz * 2.01, .026, .004))

    samples[-480:] *= np.linspace(1, 0, 480)
    samples = level(samples, rms)
    return samples / max(1, np.max(np.abs(samples)) / .43)


if __name__ == "__main__":
    for name, length, gain in [("cook", .8, .038), ("eat", .4, .044), ("harvest", .55, .043)]:
        pcm = render(name, length, gain)
        with wave.open(str(AUDIO / f"{name}.wav"), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", ""))
            output.writeframes((pcm * 32767).astype("<i2").tobytes())
