"""Run python3 tools/art/gather_audio.py to rebuild the six field cues with NumPy."""
import wave

import numpy as np

from rain_audio import AUDIO, RATE, burst, level, rng


def tone(hz, decay, attack=.001, bend=0):
    """Damped resonance with a short pitch bend at the attack."""
    t = np.arange(round(RATE * decay * 6)) / RATE
    phase = 2 * np.pi * hz * (t + bend * .012 * (1 - np.exp(-t / .012)))
    return np.sin(phase) * np.exp(-t / decay) * (1 - np.exp(-t / attack))


def render(kind):
    repairing = kind == "repair"
    samples = np.zeros(round(RATE * (.76 if repairing else .4)))

    def add(delay, sound):
        start = round(delay * RATE)
        target = samples[start:start + len(sound)]
        target += sound[:len(target)]

    def knock(at, hz, gain):
        # A dry attack, a low wooden body and a shorter off-harmonic ring.
        add(at, gain * .33 * burst(660, 4200, .005))
        add(at, gain * tone(hz, .026, bend=.12))
        add(at, gain * .58 * tone(hz * 2.67, .012))

    # Layer scattered leaves and grit around each contact.
    for _ in range(36 if kind == "cattail" else 16):
        at = rng.uniform(0, .16)
        hz = rng.uniform(650, 2300)
        add(at, rng.uniform(.035, .12) * burst(hz, hz * 2.3, rng.uniform(.002, .012)))

    if kind == "stick":
        knock(.014, 314, .82)
        knock(.041, 452, .46)
        knock(.078, 372, .32)
    elif kind == "stone":
        add(0, .35 * burst(145, 1080, .03, .006))
        for at, hz, gain in [(.035, 1020, .58), (.067, 1280, .33), (.102, 832, .14)]:
            add(at, gain * burst(920, 5300, .004))
            add(at, gain * tone(hz, .019))
            add(at, gain * .35 * tone(hz * 1.74, .012))
    elif kind == "mushroom":
        add(0, .26 * burst(110, 610, .034, .007))
        add(.044, tone(348, .026, .002, -.64))
        add(.05, .16 * burst(720, 1600, .018))
    elif kind == "berries":
        for i, hz in enumerate([446, 587, 512]):
            add(.036 * i, .54 * tone(hz, .016, bend=-.42))
            add(.036 * i, .14 * burst(390, 2100, .011))
    elif kind == "cattail":
        add(0, .42 * burst(280, 1820, .05, .019))
        add(.058, .25 * burst(1000, 3600, .028, .006))
        knock(.084, 480, .37)
    elif repairing:
        knock(0, 201, 1)
        knock(.168, 214, 1.18)
        add(.18, .25 * burst(82, 340, .043))

    # A quiet rising interval ties the different pickups together. Resolve
    # it an octave above the root when the last rail seats in its post.
    notes = [440, 659, 880] if repairing else [440, 659]
    for i, hz in enumerate(notes):
        at = .27 + .09 * i if repairing else .105 + .065 * i
        gain = .26 if repairing else .14
        add(at, gain * tone(hz, .085 if repairing else .053, .005))
        add(at, gain * .26 * tone(hz * 2.01, .024, .003))
    samples[-480:] *= np.linspace(1, 0, 480)
    samples = level(samples, .055 if repairing else .041)
    return samples / max(1, np.max(np.abs(samples)) / .43)


if __name__ == "__main__":
    for name in ["stick", "stone", "mushroom", "berries", "cattail", "repair"]:
        pcm = render(name)
        with wave.open(str(AUDIO / f"{name}.wav"), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", ""))
            output.writeframes((pcm * 32767).astype("<i2").tobytes())
